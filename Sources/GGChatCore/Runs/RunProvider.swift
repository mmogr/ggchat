import Foundation

/// What reading a run's events yields.
///
/// Every stream that is not cancelled ends with exactly one of `.ended`,
/// `.notFound`, `.refused` and `.dropped`, after any number of `.frame`s
/// with any number of `.preview`s and `.thinking`s among them.
public enum RunEvent: Sendable, Equatable {
    /// One event of the run, numbered `seq`, and what it means for the reply.
    /// A frame is applied whole, and the cursor moves to its `seq` with it, so
    /// a reply is never left holding half of one.
    case frame(seq: UInt32, events: [ChatEvent])
    /// The latest look at a picture a tool of the run is drawing. Not one of
    /// the run's numbered events: it has no `seq`, moves no cursor, and is
    /// shown and never kept.
    case preview(PreviewFrame)
    /// What the model is thinking, in one line, as gglib wrote it: the
    /// opening sentence of its newest paragraph of thinking. Not one of the
    /// run's numbered events: it has no `seq`, moves no cursor, and is shown
    /// and never kept. No event says it is over; the frame that starts
    /// answer text or a tool call, and the run's end, are what end it.
    case thinking(String)
    /// The run ended, and this is its last report.
    case ended(RunInfo)
    /// The hub does not have this run: it never did, it has dropped it, or it
    /// restarted and lost it.
    case notFound
    /// The hub, or whatever answered in its place, will not send the run: a
    /// 4xx other than `not_found`, or a report that cannot be read. Asking
    /// again would get the same answer.
    case refused(ProviderError)
    /// The stream stopped before the run ended: the hub could not be reached,
    /// answered 5xx, something else answered with a page that is not an event
    /// stream, or the connection dropped. The run may well go on; read
    /// again from the cursor once the hub can be reached.
    case dropped(ProviderError?)
}

/// A provider whose hub can own a reply, so the reply goes on without this
/// device and is read back from where it stopped. gglib's `runs` routes.
public protocol RunProvider: Provider {
    /// Starts the run `id` with the request `send` would stream, and answers
    /// it, new or already there under this id. The id is this device's: 1
    /// to 64 of `[A-Za-z0-9_-]`, a UUID string fitting.
    /// A request that draws (`ChatRequest.draws`) or names MCP servers
    /// (`ChatRequest.toolServers`) starts a chat run that carries gglib's
    /// tools, those servers' and with Draw the drawing tool, whose events
    /// are an agent's (`ChatRequest.runsAgentLoop`).
    func startRun(id: String, _ request: ChatRequest) async throws(ProviderError) -> RunInfo
    /// The events of the run `id` numbered above `after`, each read as
    /// `frames` says the run writes them, then its end.
    func runEvents(id: String, after: UInt32, frames: RunFrames) -> AsyncStream<RunEvent>
    /// Stops the run `id`. Idempotent.
    func cancelRun(id: String) async throws(ProviderError) -> RunInfo
    /// Ends the thinking of the step the run `id` is in, and lets the reply
    /// go on: gglib's press of "Wrap up thinking", the sibling of cancel.
    /// Answered with the run's info whether or not gglib sent the press on,
    /// so the answer says nothing of the thinking.
    func wrapUpRun(id: String) async throws(ProviderError) -> RunInfo
    /// The bytes of an image a tool of a run made, by the id the run named
    /// it with: gglib's `attachments` route.
    func fetchImage(id: String) async throws(HubChatsFailure) -> Data
}

extension RunProvider {
    /// The events of a run that records the chat route's chunks.
    public func runEvents(id: String, after: UInt32) -> AsyncStream<RunEvent> {
        runEvents(id: id, after: after, frames: .openai)
    }
}

/// The codes a hub that has runs answers its runs routes with.
public enum RunCode {
    public static let notFound = "not_found"
    public static let tooManyRuns = "too_many_runs"
    public static let invalidRequest = "invalid_request"
    public static let conflict = "conflict"

    /// Every one of them.
    public static let all: Set<String> = [notFound, tooManyRuns, invalidRequest, conflict]
}
