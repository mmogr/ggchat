import Foundation
import GGChatCore
import Observation

/// A reply a paired Mac is writing to one of its chats, carried on from this
/// phone. It lives in memory only: its text is read from the run's events and
/// is the Mac's to keep, and once the run ends the row the Mac saved takes
/// its place (ADR 0007). Apart from `LiveReply`, which is a reply to a
/// conversation kept here.
@Observable
public final class HubLiveReply {
    public let providerID: UUID
    public let chatID: Int64
    /// The run the Mac writes the reply in, minted here.
    public let runID: String
    /// What this phone sent, drawn under the chat until the Mac's rows hold
    /// it.
    public let question: String?
    /// The images sent with it, bytes and all, held here in memory until the
    /// run ends: a turn put again sends them again, and nothing of them is
    /// written to this phone (ADR 0007).
    let images: [DraftImage]
    /// What the turn says of the chat's Thinking choice, fixed when it is
    /// sent, so a turn put again carries the same body.
    let thinking: HubThinking?
    /// Whether the turn answers the question the chat already ends in, as a
    /// change on the Mac leaves it (ADR 0010), rather than asking one.
    let answersSaved: Bool
    /// Whether the turn asks to draw: Draw was pressed for it and its Mac
    /// could draw then. Fixed when it is sent, as `thinking` is.
    let draws: Bool
    /// The image model the turn names, fixed when it is sent, as `draws` is.
    let imageModel: UInt64?
    public internal(set) var content = ""
    public internal(set) var reasoning = ""
    /// How much of the prompt has been read, when that is the latest the
    /// reply has heard (`ChatEvent.promptProgress`), never kept.
    var progress: PromptProgress?
    /// A row for each tool the reply called, with whether it runs, is done
    /// or failed, and for one the model is still writing until that call's
    /// own line, and one for each stretch of its thinking (`LiveRows`), in
    /// the order they came. The reply's view draws these.
    var rows: [LiveRow] { liveRows.rows }
    var liveRows = LiveRows()
    /// The tool rows' text, in order.
    public var tools: [String] { liveRows.lines }
    /// The images the reply's tools made, in order, by reference: each is
    /// read from the Mac by id as it is drawn, into memory like the chat's
    /// other images.
    public internal(set) var made: [ImageRef] = []
    /// How far a tool at work has got, and what the reply waits for: shown
    /// while it is so, and never kept (`ToolWork`).
    var work = ToolWork()
    /// What the run's last finished model call counted and why it ended, once
    /// one has: the chat's reading while this reply is on screen, in memory
    /// like the rest of it.
    var usage: Usage?
    var finishReason: String?
    /// Names the reply's pauses between read-ons; see `readOnAfterAPause`.
    let key = UUID()
    /// The last of the run's events this reply holds.
    var cursor: UInt32 = 0
    /// Whether the run's thinking can be wrapped up, as the turn's `PUT` was
    /// answered or, after a relaunch, as its held run kept it; never asked
    /// for again.
    var canWrapUp = false
    /// Whether the run said it took a press of "Wrap up thinking": shown on
    /// the reasoning row while the reply is live, and, like the rest of it,
    /// never written to this phone. The Mac keeps its own mark on its row.
    var thinkingWrappedUp = false
    /// The ids the Mac holds the images under, once each was answered by
    /// `POST gglib/attachments`. A turn put again sends them only when it does not.
    @ObservationIgnored var uploaded: [String]?
    /// Whether the Mac has answered the turn's `PUT`. Until it has, the run
    /// may not exist, and the next read sends the `PUT` again under its id.
    var started = false
    /// Whether putting the reading down walks away from the run rather than
    /// stopping it: set on leaving the chat and on the way to the background,
    /// never by Stop.
    var detaching = false
    /// Whether the run has ended. The reply stays on screen until the rows
    /// the Mac saved are read in its place.
    var ended = false
    /// The reading under way, if one is.
    @ObservationIgnored var reading: Task<Void, Never>?
    /// The content's markdown, kept between deltas; see `blocks`.
    @ObservationIgnored private var markdown = LiveMarkdown()

    /// The content as markdown blocks. A delta parses only what follows the
    /// blocks it cannot change, not the whole reply again (`LiveMarkdown`).
    var blocks: [MarkdownBlock] {
        markdown.update(to: content)
        return markdown.blocks
    }

    init(
        providerID: UUID, chatID: Int64, runID: String, question: String?, images: [DraftImage] = [],
        thinking: HubThinking? = nil, answersSaved: Bool = false, draws: Bool = false, imageModel: UInt64? = nil
    ) {
        self.providerID = providerID
        self.chatID = chatID
        self.runID = runID
        self.answersSaved = answersSaved
        self.question = question
        self.images = images
        self.thinking = thinking
        self.draws = draws
        self.imageModel = imageModel
    }

    /// Whether the reply offers "Wrap up thinking": its run can be wrapped
    /// up, has not ended, and a stretch of its thinking runs, whether or not
    /// it is being read now. The stream alone says so.
    var offersWrapUp: Bool {
        canWrapUp && !ended && liveRows.thinks
    }

    /// Whether the reply shows the spinner: it has no words, its run has not
    /// ended, and no picture is being drawn or waited for in their place.
    var awaitsFirstToken: Bool {
        content.isEmpty && !ended && work.isEmpty
    }

    /// How much of the prompt has been read, while it is (`PromptReading`):
    /// nil before the first progress frame, once any text or reasoning has
    /// arrived, and once the run has ended.
    var promptBeingRead: PromptProgress? {
        content.isEmpty && reasoning.isEmpty && !ended ? progress : nil
    }

    /// Whether nothing of a reply has arrived: no word, no thought, no tool
    /// called and no image made.
    var isEmpty: Bool {
        content.isEmpty && reasoning.isEmpty && tools.isEmpty && made.isEmpty
    }

    /// Adds one event of the run to the reply. How much of its prompt has
    /// been read, its text, its reasoning, its tool calls, each with whether
    /// it runs, is done or failed, and the images
    /// they made are drawn, with how far a tool at work has got and what the
    /// reply waits for (`ToolWork`), and what a finished call counted is
    /// kept, the last one over any before it; the run's last report says how
    /// it ended. `time` is when it was read, which a stretch of thinking is
    /// timed by (`LiveRows`).
    func apply(_ event: ChatEvent, at time: Date) {
        work.apply(event)
        liveRows.take(event, at: time)
        progress = event.promptProgress
        switch event {
        case .delta(let text): content += text
        case .reasoning(let text): reasoning += text
        case .thinkingWrappedUp: thinkingWrappedUp = true
        case .images(let images, _): made += images
        case .usage(let counted, let reason):
            usage = counted
            finishReason = reason
        case .progress, .error, .finished, .tool, .toolCallPiece, .toolCalled, .toolEnded, .toolAnswered,
            .toolProgress, .waiting:
            break
        }
    }
}
