import Foundation
import GGChatCore

// How a reply in flight is written into its conversation when it ends, is
// put down, or walks away from a run the hub goes on writing.
extension AppModel {
    /// Writes what arrived into the conversation. `refusal` is a failure this
    /// app worked out rather than one a provider reported — a refused dial's
    /// sentence, or a run the hub no longer has — kept where a provider's
    /// error would be.
    ///
    /// `keepsRun` is a reply walking away from its run: whatever has arrived,
    /// nothing at all included, is written with the run's id and cursor, how
    /// the run writes its events and whether its thinking can be wrapped up,
    /// so the hub can be read on from there. See `AppModel+Runs`.
    ///
    /// A reply whose thinking was wrapped up is marked so on its message,
    /// and a message already marked stays marked whatever a later reading
    /// met. The images the reply's tools made are named on its message, after
    /// any it already names. A reply of images alone is kept, as one of
    /// text is. What its tools were called with and answered is kept on the
    /// message too, whenever the message is.
    func finish(
        _ live: LiveReply, finished: Bool, cancelled: Bool, refusal: Failure? = nil, keepsRun: Bool = false
    ) {
        defer {
            // Only the reply in flight is cleared: a run given up while it is
            // not being read is finished through here too, beside another.
            if liveReplies[live.conversationID] === live { liveReplies[live.conversationID] = nil }
        }
        // Nothing of the rows is kept, and none still counts once the reply
        // has ended, however it ended.
        live.liveRows.end()
        guard var conversation = conversations.first(where: { $0.id == live.conversationID }) else { return }
        let stamp = now()
        // A stop or a background is not a failure, however the provider put
        // it: a cancelled request can surface as a transport error, and
        // whether that arrives before the stream ends is a race.
        let error = cancelled ? nil : live.error
        let failure = refusal ?? error.map(Failure.init)
        // gglib's notice of that failure, written as text before the error
        // itself. The error is drawn, so the notice is not kept as a reply.
        let content = error != nil && Self.isAProxyNotice(live.content) ? "" : live.content
        // A run whose start was never answered keeps no cursor, which is what
        // tells the next reach to send its `PUT` again.
        let run = keepsRun ? live.runID.map { (id: $0, cursor: live.started ? live.cursor : nil) } : nil
        let frames = run != nil && live.frames == .agent ? RunFrames.agent : nil
        let canWrapUp = run != nil && live.canWrapUp
        if let continuingID = live.continuingMessageID,
            let index = conversation.messages.firstIndex(where: { $0.id == continuingID })
        {
            let ending = Ending(
                content: content, reasoning: live.reasoning, images: live.made, exchanges: live.exchanges,
                finished: finished, failure: failure, run: run, frames: frames, canWrapUp: canWrapUp,
                wrappedUp: live.thinkingWrappedUp)
            write(ending, at: index, in: &conversation)
        } else if run != nil || !content.isEmpty || !live.reasoning.isEmpty || !live.made.isEmpty || finished {
            conversation.messages.append(
                Message(
                    role: .assistant, content: content,
                    reasoning: live.reasoning.isEmpty ? nil : live.reasoning,
                    isPartial: !finished, failure: failure, createdAt: stamp, runID: run?.id, runCursor: run?.cursor,
                    images: live.made, runFrames: frames, exchanges: live.exchanges, runCanWrapUp: canWrapUp,
                    thinkingWrappedUp: live.thinkingWrappedUp))
        } else if let failure {
            // Nothing arrived and something said why. With no reply to put
            // the sentence under, it goes on the question.
            putOnTheQuestion(failure, in: &conversation)
        }
        // The reading is the last finished reply's. One that stopped or failed
        // leaves it as it was, and one that finished with no size reported
        // leaves none: an older reply's is not shown in its place.
        if finished {
            conversation.context = ContextReading(live.usage, reason: live.finishReason, model: live.model)
        }
        // A hub that refused to draw for the question will refuse again, so
        // the question stops asking: Retry sends it without a picture.
        if error?.code == ProviderError.Code.drawingUnavailable.rawValue,
            let asked = conversation.messages.lastIndex(where: { $0.role == .user })
        {
            conversation.messages[asked].draws = false
        }
        // A hub that refused the image model chosen has a list this phone
        // has not read. The question keeps its mark and the conversation
        // its choice: neither is swapped for another here.
        if Self.choiceRefusals.contains(error?.code ?? ""), let config = provider(for: conversation) {
            Task { [weak self] in await self?.askAboutDrawing(config) }
        }
        if !keepsRun { markUnreadUnlessRead(&conversation, stoppedHere: live.stoppedHere) }
        conversation.updatedAt = stamp
        if let providerID = conversation.providerID {
            if finished { heard(providerID) } else if let error { note(error, from: providerID) }
        }
        if let error {
            streamErrors[conversation.id] = error
            noteEngineRefusal(error, of: live.model, in: conversation)
            log.log(.error, "stream ended with \(error.code ?? "no code"): \(error.whereToLook)")
        }
        update(conversation)
    }

    /// Adds what arrived to the message it streamed into. A reply left with
    /// nothing in it, which only a run's placeholder can be, is not kept: its
    /// failure, if it has one, goes on the question instead.
    private func write(_ ending: Ending, at index: Int, in conversation: inout Conversation) {
        var message = conversation.messages[index]
        message.content += ending.content
        if !ending.reasoning.isEmpty {
            message.reasoning = (message.reasoning ?? "") + ending.reasoning
        }
        message.isPartial = !ending.finished
        message.failure = ending.failure
        message.runID = ending.run?.id
        message.runCursor = ending.run?.cursor
        message.runFrames = ending.frames
        message.runCanWrapUp = ending.canWrapUp
        message.thinkingWrappedUp = message.thinkingWrappedUp || ending.wrappedUp
        message.images += ending.images.filter { image in !message.images.contains { $0.id == image.id } }
        message.exchanges.merge(ending.exchanges)
        guard ending.run == nil, !ending.finished, message.holdsNothing else {
            conversation.messages[index] = message
            return
        }
        conversation.messages.remove(at: index)
        if let failure = ending.failure { putOnTheQuestion(failure, in: &conversation) }
    }

    /// Puts a failure on the last message when it is the question.
    private func putOnTheQuestion(_ failure: Failure, in conversation: inout Conversation) {
        guard let last = conversation.messages.indices.last, conversation.messages[last].role == .user else { return }
        conversation.messages[last].failure = failure
    }

    /// Whether a reply is nothing but gglib's own notice of a failure, which
    /// it writes as ordinary text before the error itself, for clients that
    /// cannot draw an error inside a stream (`gglib-proxy/src/forward.rs`,
    /// `visible_content_frame`). This app draws the error, so when a stream
    /// ended with one the notice is dropped. Kept, it would be the reply, and
    /// Continue would send it back to the model as the start of one.
    ///
    /// The marker is `[proxy] `, space included, within the first three
    /// characters: the notice starts with an emoji, which is one `Character`
    /// however many bytes it takes. The space matters. gglib's
    /// reasoning-only notice reads `[proxy: reasoning-only response]` and is
    /// followed by real output from the model, which must never be dropped.
    /// Every notice this matches is written before generation starts, so no
    /// text from the model can come before one.
    static func isAProxyNotice(_ content: String) -> Bool {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let marker = trimmed.range(of: "[proxy] ") else { return false }
        return trimmed.distance(from: trimmed.startIndex, to: marker.lowerBound) <= 3
    }
}

/// What a reply in flight leaves in the message it streamed into.
private struct Ending {
    var content: String
    var reasoning: String
    var images: [ImageRef]
    var exchanges: [ToolExchange]
    var finished: Bool
    var failure: Failure?
    var run: (id: String, cursor: UInt32?)?
    var frames: RunFrames?
    var canWrapUp: Bool
    var wrappedUp: Bool
}
