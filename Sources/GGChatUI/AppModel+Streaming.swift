import Foundation
import GGChatCore

extension AppModel {
    /// Whether this conversation has a reply in flight.
    public func isStreaming(_ conversationID: UUID) -> Bool {
        liveReplies[conversationID] != nil
    }

    /// The last failure of a stream in this conversation, as the provider
    /// reported it, for as long as the app runs. What the transcript draws is
    /// the `failure` kept on the message that ended the turn, which is what
    /// outlives a relaunch.
    public func streamError(for conversationID: UUID) -> ProviderError? {
        streamErrors[conversationID]
    }

    /// Appends the user's message and streams the reply.
    @discardableResult
    public func send(_ text: String) -> Task<Void, Never>? {
        guard let conversation = appendTurn(text, images: [], draws: false) else { return nil }
        return stream(conversation, continuing: nil)
    }

    /// Appends the user's turn to the open conversation and answers it, or
    /// nil when the turn has neither text nor an image, or the conversation
    /// cannot take one now. `draws` is kept on the turn only when its hub
    /// said it can draw (`drawRefusal`): a question marked so is one whose
    /// run was asked to draw.
    func appendTurn(_ text: String, images: [ImageRef], draws: Bool) -> Conversation? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !images.isEmpty, var conversation = selectedConversation, takesTurn(conversation)
        else { return nil }
        let stamp = now()
        let marked = draws && drawRefusal(for: conversation) == nil
        conversation.messages.append(
            Message(role: .user, content: trimmed, createdAt: stamp, images: images, draws: marked))
        conversation.updatedAt = stamp
        update(conversation)
        return conversation
    }

    /// Whether a turn can be added now: this conversation has no reply in
    /// flight, and no hub is still writing one of its replies. Another
    /// conversation's reply is no reason to wait: gglib queues a second
    /// request, and a server that runs two at once answers both.
    func takesTurn(_ conversation: Conversation) -> Bool {
        !isStreaming(conversation.id) && !conversation.messages.contains(where: \.isBeingWritten)
    }

    /// Re-sends the conversation with its partial reply as the last message,
    /// so the model carries on from where it stopped. See ADR 0002.
    @discardableResult
    public func continueReply() -> Task<Void, Never>? {
        guard let conversation = selectedConversation, !isStreaming(conversation.id),
            let last = conversation.messages.last, last.role == .assistant, last.isPartial, !last.isBeingWritten
        else { return nil }
        return stream(conversation, continuing: last.id)
    }

    /// Asks the last question again. The last message is the user's and
    /// nothing is under it: the request was refused before its first token,
    /// or stopped, or the app went to the background first. There is no
    /// partial to keep and nothing to continue, so the question itself goes
    /// again, and no second copy of it is added.
    ///
    /// Nothing is sent until the user presses it, which is ADR 0002's rule,
    /// and there is no reply here for that rule to protect.
    ///
    /// A refusal on the question is cleared only once the request is on its
    /// way, or waiting for its session, so a conversation whose provider has
    /// gone, or that has no model, keeps its sentence and says why nothing
    /// was sent.
    ///
    /// A question sent with Draw asks for a picture again, while its hub
    /// can still draw; once it cannot, the question goes without, and is
    /// no longer marked as one that draws. A hub that can draw, but not
    /// with the image model the conversation chose, is asked all the same,
    /// naming that model: it refuses with its reason, and the picture is
    /// never drawn with another.
    @discardableResult
    public func retry() -> Task<Void, Never>? {
        guard var conversation = selectedConversation, !isStreaming(conversation.id),
            let last = conversation.messages.indices.last, conversation.messages[last].role == .user
        else { return nil }
        conversation.messages[last].failure = nil
        if conversation.messages[last].draws, hubCannotDraw(for: conversation) {
            conversation.messages[last].draws = false
        }
        guard let task = stream(conversation, continuing: nil) else { return nil }
        update(conversation)
        return task
    }

    /// Puts this conversation's reply in flight down, if it has one. A run is
    /// cancelled on its hub, where the background only walks away from it;
    /// the reading task tells the two apart by `LiveReply.detaching`, which
    /// only the background sets.
    public func stop(_ conversationID: UUID) {
        guard let live = liveReplies[conversationID] else { return }
        live.stoppedHere = true
        live.task?.cancel()
    }

    @discardableResult
    func stream(_ conversation: Conversation, continuing: UUID?) -> Task<Void, Never>? {
        guard let config = provider(for: conversation) else {
            lastError = "This conversation has no provider. Add one, then pick it."
            return nil
        }
        guard let modelID = model(for: conversation) else {
            lastError = "Pick a model first."
            return nil
        }
        guard !refusesForARemoval(modelID, on: config) else { return nil }
        let request: ChatRequest
        do {
            request = try chatRequest(
                model: modelID, messages: conversation.requestMessages, of: conversation, for: config)
        } catch {
            lastError = error.errorDescription
            return nil
        }
        // A session that is not up is waited for, not refused: a pipe that
        // is not connected, and this device's engine while it is not serving,
        // which the wait serves (ADR 0006, ADR 0015).
        let waits = waitsForSession(config)
        let ready = waits ? nil : makeProvider(for: config)
        if !waits, ready == nil { return nil }
        streamErrors[conversation.id] = nil
        let live = LiveReply(conversationID: conversation.id, continuingMessageID: continuing)
        live.model = modelID
        live.waitingFor = waits ? config.id : nil
        liveReplies[conversation.id] = live
        let task = Task { [weak self] in
            var connected = ready
            if connected == nil { connected = await self?.providerOnceConnected(config, for: live) }
            guard let provider = connected else { return }
            // A paired Mac's reply is a run once its gglib says it serves
            // them, which is read first when it is not known yet.
            if config.isPairedMac { await self?.learnGGLib(config) }
            if let hub = self?.runHub(provider, for: config) {
                await self?.startRun(request, on: hub, live: live)
            } else {
                await self?.streamChat(request, on: provider, live: live)
            }
        }
        live.task = task
        return task
    }

    /// Streams the reply from `chat/completions`, the way every reply to a
    /// server without runs goes.
    func streamChat(_ request: ChatRequest, on provider: any Provider, live: LiveReply) async {
        var finished = false
        for await event in provider.stream(request) {
            if case .finished = event { finished = true }
            apply(event, to: live)
        }
        let cancelled = Task.isCancelled
        finish(live, finished: finished && !cancelled, cancelled: cancelled)
    }

    /// Adds one event to the reply in flight. The end of a reply is not one of
    /// them: the chat route and a run each say it in their own way. What a
    /// finished call counted is kept, the last one over any before it: the
    /// chat route says it as it finishes, and a run in a frame of its own.
    /// A run with gglib's tools, one that draws or one with a Mac's MCP
    /// servers, also says what each tool was called with and answered,
    /// which `finish` keeps with the reply, and its row shows while the
    /// reply is written, running, done or failed (`LiveRows`), which nothing
    /// keeps; one that draws also says how far
    /// its picture has got (`ToolWork`) and names the images it made, whose
    /// bytes `keepImages` has stored by the time they are named here, and
    /// which call made them, which is kept on that call's exchange. Its
    /// thinking is a row as well, timed by the model's clock (`LiveRows`),
    /// on every route.
    func apply(_ event: ChatEvent, to live: LiveReply) {
        live.work.apply(event)
        live.liveRows.take(event, at: now())
        live.progress = event.promptProgress
        switch event {
        case .delta(let text): live.content += text
        case .reasoning(let text): live.reasoning += text
        case .thinkingWrappedUp: live.thinkingWrappedUp = true
        case .error(let error): live.error = error
        case .usage(let usage, let reason):
            live.usage = usage
            live.finishReason = reason
        case .finished(let reason, let usage):
            live.usage = usage
            live.finishReason = reason
        case .images(let images, _):
            live.made += images.filter { image in !live.made.contains { $0.id == image.id } }
            live.exchanges.take(event)
        case .toolCalled, .toolAnswered: live.exchanges.take(event)
        case .tool, .toolCallPiece, .progress, .toolProgress, .toolEnded, .waiting: break
        }
    }

    /// The provider to stream through once the session is up, or nil when
    /// the wait ended another way, in which case the reply is finished here:
    /// as Stop finishes it, or with the refused dial's or serve's sentence.
    private func providerOnceConnected(_ config: ProviderConfig, for live: LiveReply) async -> (any Provider)? {
        switch await waitForSession(config, for: live.conversationID) {
        case .connected(let provider):
            live.waitingFor = nil
            return provider
        case .refused(let failure):
            finish(live, finished: false, cancelled: false, refusal: failure)
        case .calledOff:
            finish(live, finished: false, cancelled: true)
        }
        return nil
    }

    /// What to do about a failure, from the provider behind this
    /// conversation, or nil when the sentence and the line under it already
    /// say it. Two codes have any. `invalid_api_key`'s remedy is a new key,
    /// and where one comes from depends on the kind of provider: a pipe pairs
    /// again, a server takes its key from whoever runs it, and this device's
    /// engine makes a new one each time it is served. Core cannot tell them
    /// apart, and a server's user must never be told to run a gglib command.
    /// `model_does_not_fit` is this device's engine refusing a model too big
    /// for it, whose sentence says to use a smaller one; this says where.
    ///
    /// Plain text rather than markdown, because it carries the provider's
    /// name, and a name is not markup. It says "try again" rather than naming
    /// a button, because it is drawn under a partial reply too, where the
    /// button is Continue.
    public func advice(for failure: Failure, in conversation: Conversation) -> String? {
        guard let config = provider(for: conversation) else { return nil }
        switch failure.code.flatMap(ProviderError.Code.init(rawValue:)) {
        case .invalidAPIKey?:
            switch config.kind {
            case .pipe:
                return "If a key changed there, it reaches the tunnel within seconds, so try again first. "
                    + "If it still refuses, run \u{201C}gglib remote invite\u{201D} on that machine and paste what "
                    + "it shows under Providers › \(config.name) › Pairing string."
            case .openAICompatible:
                return "Check the API key under Providers › \(config.name)."
            case .onDevice:
                return "\(config.name) gives its engine a new key each time it starts it. Close ggchat and open "
                    + "it again, then try again."
            }
        case .modelDoesNotFit? where config.kind == .onDevice:
            return "Pick a smaller model for \(config.name) from the model list under the chat."
        default:
            return nil
        }
    }
}
