import Foundation
import GGChatCore
import Observation

/// The reply being streamed right now. Only the last row observes it, so a
/// token touches one view and the transcript above it never re-lays out.
@Observable
public final class LiveReply {
    public let conversationID: UUID
    /// Set when Continue, or reading on from a run, streams into an existing
    /// message.
    public let continuingMessageID: UUID?
    public var content = ""
    public var reasoning = ""
    /// How much of the prompt has been read, only while that is the latest
    /// event the reply has heard: a run that reads its prompt, calls a tool
    /// and reads again leaves no full count up while the tool runs. It
    /// lives here only: `finish` never reads it, so it is never stored.
    public var progress: PromptProgress?
    public var error: ProviderError?
    /// How far a picture being drawn has got, the latest look at it, and
    /// what the reply waits for: shown while it is so, and never kept
    /// (`ToolWork`).
    var work = ToolWork()
    /// A row for each tool the reply called, while it is read here, with
    /// whether it runs, is done or failed, and for one the model is still
    /// writing until that call's own line, and one for each stretch of its
    /// thinking (`LiveRows`), in the order they came. The reply's view draws
    /// these.
    var rows: [LiveRow] { liveRows.rows }
    var liveRows = LiveRows()
    /// The tool rows' text, in order.
    public var tools: [String] { liveRows.lines }
    /// The images the reply's tools made, in order, by reference. Their
    /// bytes are in this device's store by the time one is named here, and
    /// `finish` names them on the reply's message.
    public internal(set) var made: [ImageRef] = []
    /// The tools the reply called and what each answered, in order. Not
    /// drawn while the reply is written, which has `rows` for that;
    /// `finish` keeps them on the reply's message, under which they are
    /// drawn, and a reply read on starts with the ones its message holds,
    /// so an answer that arrives then finds its call.
    var exchanges: [ToolExchange] = []
    /// How the run writes its events, as its `PUT` was answered or, for a
    /// reply read on, as its message kept it.
    var frames = RunFrames.openai
    /// Whether the run's thinking can be wrapped up, as its `PUT` was
    /// answered or, for a reply read on, as its message kept it; never asked
    /// for again. False for a reply that is not a run.
    var canWrapUp = false
    /// Whether the run said it took a press of "Wrap up thinking": shown on
    /// the reasoning row at once, and kept on the reply's message.
    var thinkingWrappedUp = false
    /// What the last finished model call counted and why it ended, and the
    /// model the reply was asked of. `finish` makes the conversation's
    /// reading of them, and only for a reply that finished.
    var usage: Usage?
    var finishReason: String?
    var model: String?
    /// The provider whose session this reply is waiting for, a pipe until it
    /// connects or this device's engine until it serves; nil while it
    /// streams. See `AppModel+Waiting`.
    public internal(set) var waitingFor: UUID?
    /// The run the hub is writing this reply in, when it is one; see
    /// `AppModel+Runs`.
    public internal(set) var runID: String?
    /// The last of the run's events this reply holds, stored text included.
    var cursor: UInt32 = 0
    /// Whether the hub has answered the run's `PUT`. Until it has, the run may
    /// not exist, and the next reach sends the `PUT` again under the same id.
    var started = false
    /// Whether putting this reply down walks away from its run rather than
    /// stopping it: set on the way to the background, never by Stop.
    var detaching = false
    /// Whether the person stopped this reply, which is then never unread.
    var stoppedHere = false
    /// The task streaming this reply, or reading it on from its run.
    /// Cancelling it puts the reply down; see `AppModel.stop`.
    @ObservationIgnored var task: Task<Void, Never>?
    /// The content's markdown, kept between tokens; see `blocks`.
    @ObservationIgnored private var markdown = LiveMarkdown()

    /// The content as markdown blocks. A token parses only what follows the
    /// blocks it cannot change, not the whole reply again (`LiveMarkdown`).
    var blocks: [MarkdownBlock] {
        markdown.update(to: content)
        return markdown.blocks
    }

    init(conversationID: UUID, continuingMessageID: UUID?) {
        self.conversationID = conversationID
        self.continuingMessageID = continuingMessageID
    }

    /// Whether the reply offers "Wrap up thinking": its run can be wrapped
    /// up and a stretch of its thinking runs. The stream alone says so, and
    /// a press, or the answer to one, changes nothing of it.
    var offersWrapUp: Bool {
        canWrapUp && liveRows.thinks
    }

    /// Whether the reply shows the spinner: nothing of it has arrived, and no
    /// picture is being drawn or waited for in its place.
    var awaitsFirstToken: Bool {
        content.isEmpty && reasoning.isEmpty && work.isEmpty && made.isEmpty
    }

    /// How much of the prompt has been read, while it is (`PromptReading`):
    /// nil before the first progress frame, and once any text or reasoning
    /// has arrived.
    var promptBeingRead: PromptProgress? {
        content.isEmpty && reasoning.isEmpty ? progress : nil
    }
}
