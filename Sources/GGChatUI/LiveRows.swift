import Foundation
import GGChatCore

/// One row of what a reply being written shows, in the order things
/// happened: what kind of row it is, one line of text, its state, and a
/// detail drawn after the text. Every kind is drawn alike (`LiveRowView`),
/// so a row of another kind can join the list with no change to these.
/// Shown, never kept.
struct LiveRow: Equatable, Identifiable {
    enum Kind: Equatable {
        /// A tool the reply calls, or one the model is still writing.
        case tool
        /// A stretch of the model's thinking: gglib's line of it while it
        /// thinks, where gglib sends one, or the plain word, and how long
        /// it thought once it has.
        case thinking
    }

    enum State: Equatable {
        case running, done, failed
    }

    /// Its place in the list, which it keeps whatever it comes to say.
    let id: Int
    let kind: Kind
    var text: String
    var state: State
    /// What is drawn after the text: how long the call took once it is
    /// done, in gglib's words as they came, or that it failed; how long a
    /// stretch of thinking lasted once it is over. None while it runs,
    /// when gglib did not say, or when the thinking lasted under a second.
    var detail: String?
    /// The call the row is of, once that call has come: its end is read by
    /// it.
    var callID: String?
    /// When a thinking row's first thinking text came, which its time is
    /// counted from while it runs, and when its last did, which it is
    /// counted to once it is over.
    var began: Date?
    var lastThought: Date?

    /// The detail of a row whose tool said it failed.
    static let failedWord = "failed"
    /// What a thinking row says while no line of gglib's is shown.
    static let thinkingWord = "Thinking"
    /// What a thinking row says once the stretch is over.
    static let thoughtWord = "Thought"

    /// A time as a thinking row shows it, in whole seconds, "3s", and from
    /// a minute on in minutes and seconds, the seconds in two digits so the
    /// count keeps its width as it runs: "3m 04s". There are no hours: an
    /// hour is "60m 00s".
    static func timeShown(_ interval: TimeInterval) -> String {
        let whole = wholeSeconds(interval)
        guard whole >= 60 else { return "\(whole)s" }
        let seconds = whole % 60
        return "\(whole / 60)m \(seconds < 10 ? "0" : "")\(seconds)s"
    }

    /// A time as VoiceOver hears it, in whole seconds, "3 seconds", and
    /// from a minute on in minutes and seconds, "3 minutes 4 seconds", the
    /// seconds left out when there are none: "3 minutes".
    static func timeSpoken(_ interval: TimeInterval) -> String {
        let whole = wholeSeconds(interval)
        let seconds = whole % 60 == 1 ? "1 second" : "\(whole % 60) seconds"
        guard whole >= 60 else { return seconds }
        let minutes = whole / 60 == 1 ? "1 minute" : "\(whole / 60) minutes"
        return whole.isMultiple(of: 60) ? minutes : "\(minutes) \(seconds)"
    }

    private static func wholeSeconds(_ interval: TimeInterval) -> Int {
        interval > 0 ? Int(interval.rounded(.down)) : 0
    }

    /// What VoiceOver hears, as gglib's window says it: "Read File:
    /// Cargo.lock done.", "… failed.", or "… running." while it runs. A
    /// thinking row is "Thinking." or "Thinking: " and its line while it
    /// runs, and "Thought." once it is over.
    var spoken: String {
        switch (kind, state) {
        case (.thinking, .running): text == Self.thinkingWord ? "Thinking." : "Thinking: \(text)"
        case (.thinking, _): "Thought."
        case (.tool, .running): "\(text) running."
        case (.tool, .done): "\(text) done."
        case (.tool, .failed): "\(text) failed."
        }
    }

    /// What VoiceOver hears after the words: how long a call that is done
    /// took, when gglib said, and how long a stretch of thinking that is
    /// over lasted. Never a time that still counts, which would be heard
    /// again every second.
    var spokenTime: String? {
        guard state == .done else { return nil }
        guard kind == .thinking else { return detail }
        return thoughtFor.map(Self.timeSpoken)
    }

    /// How long a thinking row's stretch lasted, from its first thinking
    /// text to its last, when that is a whole second or more. A stretch
    /// read all at once, as one that was over before this device began to
    /// read the reply, has no time worth saying, so it has none: the row
    /// says "Thought", never "Thought 0s".
    var thoughtFor: TimeInterval? {
        guard kind == .thinking, let began, let lastThought else { return nil }
        let interval = lastThought.timeIntervalSince(began)
        return interval >= 1 ? interval : nil
    }
}

/// The rows a reply being written shows, one for each call and one for
/// each stretch of thinking, in order. A row for a call the model is still
/// writing (`ChatEvent.tool`'s `writing`) stands only until the next tool
/// line, which takes its place: a later count for the same call, or the
/// call itself once it is written. gglib sends a call's counts before the
/// call, but a count of the next call can take a count's place before its
/// own call comes, so only the rows of calls written are sure to stand.
///
/// A call's row runs until its call ends, and is then done, with how long
/// it took when gglib says, or failed when the tool said so. It is changed
/// in place, by the call's id, which the call's own event brings right
/// after its line; a row is never taken out and put back. Shown, never
/// kept: a finished reply has its rows instead (`ToolCallRows`).
///
/// A thinking row is added at a stretch's first thinking text and shows
/// gglib's line (`RunEvent.thinking`) in place as each comes, or the plain
/// word where none does. No event says the line is over: answer text that
/// has text, a tool line, a call and a chunk's piece of a call end the
/// stretch, as does the reply's end, and the row is then done, its line
/// gone, with how long it thought, from its first thinking text to its
/// last, when that is a second or more. Thinking after that is a new row. The list reads no clock: each
/// event comes with the time it was read at.
struct LiveRows: Equatable {
    private(set) var rows: [LiveRow] = []
    /// The row of a call still being written, if there is one.
    private var writing: Int?
    /// The row the last event made for a call's own line, which the call
    /// that follows it names.
    private var awaitsCall: Int?
    /// The thinking row still running, if there is one.
    private var thinking: Int?

    /// The tool rows' text, in order.
    var lines: [String] { rows.filter { $0.kind == .tool }.map(\.text) }

    /// Whether a stretch of thinking runs now: thinking text has come, and
    /// nothing that ends a stretch since.
    var thinks: Bool { thinking != nil }

    /// Takes one event of the reply, every one of them, so that a call only
    /// names the row made by the line just before it, read at `time`.
    mutating func take(_ event: ChatEvent, at time: Date) {
        let awaited = awaitsCall
        awaitsCall = nil
        if Self.endsThinking(event) { settleThinking() }
        switch event {
        case .reasoning(let text) where !text.isEmpty:
            think(at: time)
        case .tool(let line, let writing):
            take(line, writing: writing)
        case .toolCalled(let call):
            if let awaited { rows[awaited].callID = call.callID }
        case .toolEnded(let callID):
            settle(callID) { row in if row.state == .running { row.state = .done } }
        case .toolAnswered(let callID, _, let failed, let duration):
            settle(callID) { row in
                row.state = failed == true ? .failed : .done
                row.detail = failed == true ? LiveRow.failedWord : duration
            }
        default: break
        }
    }

    /// gglib's line of what the model is thinking, shown in place on the
    /// thinking row that runs. With none running, or with no text, it is
    /// dropped.
    mutating func say(_ line: String) {
        guard let thinking, !line.isEmpty else { return }
        rows[thinking].text = line
    }

    /// The reply has ended: a stretch of thinking is over, and a call still
    /// being written never will be, so its row goes.
    mutating func end() {
        settleThinking()
        if let writing { rows.remove(at: writing) }
        writing = nil
        awaitsCall = nil
    }

    /// Whether an event ends a stretch of thinking, as gglib's rule has it:
    /// answer text with text, a call being written or started, and a
    /// chunk's piece of a call. Empty text, progress and the rest do not.
    private static func endsThinking(_ event: ChatEvent) -> Bool {
        switch event {
        case .delta(let text): !text.isEmpty
        case .tool, .toolCalled, .toolCallPiece: true
        default: false
        }
    }

    private mutating func think(at time: Date) {
        if let thinking {
            rows[thinking].lastThought = time
            return
        }
        thinking = rows.count
        rows.append(
            LiveRow(
                id: rows.count, kind: .thinking, text: LiveRow.thinkingWord, state: .running, began: time,
                lastThought: time))
    }

    private mutating func settleThinking() {
        guard let index = thinking else { return }
        thinking = nil
        rows[index].state = .done
        rows[index].text = LiveRow.thoughtWord
        rows[index].detail = rows[index].thoughtFor.map(LiveRow.timeShown)
    }

    private mutating func take(_ line: String, writing isWriting: Bool) {
        let index: Int
        if let writing {
            index = writing
            rows[index].text = line
        } else {
            index = rows.count
            rows.append(LiveRow(id: rows.count, kind: .tool, text: line, state: .running))
        }
        writing = isWriting ? index : nil
        awaitsCall = isWriting ? nil : index
    }

    /// Changes the row of the call `callID` names, if there is one.
    private mutating func settle(_ callID: String, _ change: (inout LiveRow) -> Void) {
        guard let index = rows.lastIndex(where: { $0.callID == callID }) else { return }
        change(&rows[index])
    }
}
