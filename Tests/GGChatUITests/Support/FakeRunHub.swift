import Foundation
import GGChatCore
import Synchronization

/// A gglib hub with runs, in process: one reply, recorded as frames numbered
/// from 1, that every run it starts writes. Reads can be told to hold, as a
/// reply still being written does, or to drop once, as a connection does.
final class FakeRunHub: RunProvider, DrawingProvider {
    enum Start: Sendable {
        case runs
        case refused(ProviderError)
    }

    struct State {
        var start = Start.runs
        var frames: [[ChatEvent]]
        var ending = RunStatus.completed
        var error: RunError?
        /// The model the run's last report says it was sent to.
        var reportsModel: String?
        /// The models it lists, in place of `MockProvider.sampleModels`.
        var models: [ModelInfo]?
        /// What its list says of its gglib: one that serves everything, as
        /// it stands.
        var gglib: GGLibServer? = .serving("0.35.0")
        /// A read passes on frames up to this seq, then holds the stream
        /// open, as a run still being written does; nil ends it.
        var holdAt: UInt32?
        /// The next read passes on frames up to this seq, then drops.
        var dropAt: UInt32?
        /// Sends every frame whatever `after` asked for.
        var ignoresAfter = false
        /// Answers every read `not_found`.
        var forgotten = false
        /// Answers every read with this alone: a refusal, or a drop.
        var readAnswer: RunEvent?
        /// How many `PUT`s start the run and then lose their answer on the
        /// way back, as a transport error.
        var putsLost = 0
        /// Answers every cancel with a transport error.
        var cancelFails = false
        /// Every press of wrap-up, by run, what each is refused with,
        /// whether each waits until this is set false again, and how many
        /// had been called off by the time they were answered.
        var wrapUps: [String] = []
        var wrapUpFailure: ProviderError?
        var holdsWrapUps = false
        var wrapUpsCalledOff = 0
        var starts: [(id: String, request: ChatRequest)] = []
        var reads: [(id: String, after: UInt32)] = []
        var cancels: [String] = []
        var chats: [ChatRequest] = []
        /// What the hub says of drawing, or the error it answers with, and
        /// how often it was asked. As it stands, a gglib from before drawing.
        var drawing: Result<Drawing, ProviderError> = .success(Drawing(available: false))
        var drawingAsked = 0
        /// What it says of a message that names an image model, by the
        /// model's id, and each id it was asked to judge, in order. One it
        /// has no answer for is answered as a message that names none.
        var judgements: [UInt64: Drawing] = [:]
        var judged: [UInt64] = []
        /// The look at a picture a read sends after the frame numbered so,
        /// once the frame itself has been passed on.
        var previews: [UInt32: PreviewFrame] = [:]
        /// gglib's line of what the model is thinking that a read sends
        /// after the frame numbered so, once the frame itself has been
        /// passed on.
        var lines: [UInt32: String] = [:]
        /// How each read was asked to read its frames, in order.
        var readFrames: [RunFrames] = []
        /// Answers a run that draws as a gglib from before `frames` would:
        /// with no word on how its events are written.
        var saysNoFrames = false
        /// What a run that draws says of its frames, in place of `agent`.
        var saysFrames: RunFrames?
        /// What the answer to a run's `PUT` says of whether its thinking can
        /// be wrapped up: as it stands, a gglib from before the press.
        var canWrapUp = false
        /// The images the hub holds, by id, the id of every one read, and
        /// what the next reads are answered with, one failure each.
        var images: [String: Data] = [:]
        var fetches: [String] = []
        var fetchFailures: [HubChatsFailure] = []
        /// The reads holding their streams open, to end with `release()`.
        var held: [(id: String, continuation: AsyncStream<RunEvent>.Continuation)] = []
    }

    let state: Mutex<State>
    /// The pictures it is asked to draw again (`FakePictures`).
    let pictures = FakePictures()

    init(frames: [[ChatEvent]]) {
        state = Mutex(State(frames: frames))
    }

    /// The reply the frames add up to, as a run's reader applies them.
    static func frames(ofText text: String, reasoning: String) -> [[ChatEvent]] {
        MockProvider.tokens(of: reasoning).map { [.reasoning($0)] } + MockProvider.tokens(of: text).map { [.delta($0)] }
    }

    func with<T>(_ body: (inout State) -> T) -> T {
        state.withLock { body(&$0) }
    }

    func models() async throws -> [ModelInfo] {
        with(\.models) ?? MockProvider.sampleModels
    }

    func modelList() async throws -> ModelList {
        ModelList(models: try await models(), gglib: with(\.gglib))
    }

    func drawing(judging imageModel: UInt64?) async throws(ProviderError) -> Drawing {
        try with { state in
            guard let imageModel else {
                state.drawingAsked += 1
                return state.drawing
            }
            state.judged.append(imageModel)
            return state.judgements[imageModel].map { .success($0) } ?? state.drawing
        }.get()
    }

    /// The chat route, for a hub whose gglib does not say it serves runs.
    func stream(_ request: ChatRequest) -> AsyncStream<ChatEvent> {
        with { $0.chats.append(request) }
        return AsyncStream { continuation in
            continuation.yield(.delta("the old way"))
            continuation.yield(.finished(reason: "stop", usage: nil))
            continuation.finish()
        }
    }

    func startRun(id: String, _ request: ChatRequest) async throws(ProviderError) -> RunInfo {
        let (start, lost) = with { state in
            state.starts.append((id, request))
            state.putsLost -= 1
            return (state.start, state.putsLost >= 0)
        }
        if lost { throw .transport("the answer was lost") }
        switch start {
        case .runs:
            let agent = request.runsAgentLoop
            let frames: RunFrames? = agent && !with(\.saysNoFrames) ? with(\.saysFrames) ?? .agent : nil
            return info(id, .queued, lastSeq: 0, frames: frames, canWrapUp: with(\.canWrapUp))
        case .refused(let error): throw error
        }
    }

    func runEvents(id: String, after: UInt32, frames: RunFrames) -> AsyncStream<RunEvent> {
        let (events, holds) = with { state -> ([RunEvent], Bool) in
            state.reads.append((id, after))
            state.readFrames.append(frames)
            if state.forgotten { return ([.notFound], false) }
            if let answer = state.readAnswer { return ([answer], false) }
            let limit = state.dropAt ?? state.holdAt ?? UInt32(state.frames.count)
            var events: [RunEvent] = []
            for (index, frame) in state.frames.enumerated() {
                let seq = UInt32(index + 1)
                guard seq <= limit, state.ignoresAfter || seq > after else { continue }
                events.append(.frame(seq: seq, events: frame))
                if let preview = state.previews[seq] { events.append(.preview(preview)) }
                if let line = state.lines[seq] { events.append(.thinking(line)) }
            }
            if state.dropAt != nil {
                state.dropAt = nil
                return (events + [.dropped(.transport("the connection dropped"))], false)
            }
            // A cancelled run ends, as the hub ends one it has cancelled.
            if state.holdAt != nil, !state.cancels.contains(id) { return (events, true) }
            let status = state.cancels.contains(id) ? .cancelled : state.ending
            let end = info(id, status, lastSeq: limit, error: state.error, model: state.reportsModel)
            return (events + [.ended(end)], false)
        }
        return AsyncStream { continuation in
            for event in events { continuation.yield(event) }
            if holds {
                with { $0.held.append((id, continuation)) }
            } else {
                continuation.finish()
            }
        }
    }

    /// Ends every held read with the rest of its frames and the run's end,
    /// and holds no more.
    func release() {
        let (held, frames, status, from, model) = with { state in
            defer {
                state.held = []
                state.holdAt = nil
            }
            return (state.held, state.frames, state.ending, state.holdAt ?? 0, state.reportsModel)
        }
        for (id, continuation) in held {
            for (index, frame) in frames.enumerated() where UInt32(index + 1) > from {
                continuation.yield(.frame(seq: UInt32(index + 1), events: frame))
            }
            continuation.yield(.ended(info(id, status, lastSeq: UInt32(frames.count), model: model)))
            continuation.finish()
        }
    }

    func cancelRun(id: String) async throws(ProviderError) -> RunInfo {
        let fails = with { state in
            state.cancels.append(id)
            return state.cancelFails
        }
        if fails { throw .transport("the hub could not be reached") }
        return info(id, .cancelled, lastSeq: 0)
    }

    /// Answered with the run's info, as gglib answers a press it sent on and
    /// one it did not alike.
    func wrapUpRun(id: String) async throws(ProviderError) -> RunInfo {
        let failure = with { state in
            state.wrapUps.append(id)
            return state.wrapUpFailure
        }
        while with({ $0.holdsWrapUps }) { await Task.yield() }
        if Task.isCancelled { with { $0.wrapUpsCalledOff += 1 } }
        if let failure { throw failure }
        return info(id, .inProgress, lastSeq: 0)
    }

    func fetchImage(id: String) async throws(HubChatsFailure) -> Data {
        let (data, failure) = with { state -> (Data?, HubChatsFailure?) in
            state.fetches.append(id)
            return (state.images[id], state.fetchFailures.isEmpty ? nil : state.fetchFailures.removeFirst())
        }
        if let failure { throw failure }
        guard let data else { throw .notFound }
        return data
    }

    private func info(
        _ id: String, _ status: RunStatus, lastSeq: UInt32, error: RunError? = nil, model: String? = nil,
        frames: RunFrames? = nil, canWrapUp: Bool = false
    ) -> RunInfo {
        RunInfo(
            id: id, kind: .chat, status: status, model: model, createdAtMs: 1_790_000_000_000, lastSeq: lastSeq,
            error: error, frames: frames, canWrapUp: canWrapUp)
    }
}
