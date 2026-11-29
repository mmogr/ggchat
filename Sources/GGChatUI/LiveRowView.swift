import SwiftUI

/// The rows a reply being written shows, in the order things happened, in
/// either kind of chat (`LiveRows`), each drawn alike, and "Wrap up
/// thinking" after the time of the stretch of thinking that runs, when the
/// reply offers it (`wrapUp`).
struct LiveRowsView: View {
    let rows: [LiveRow]
    /// What a press of "Wrap up thinking" does, while the reply offers it:
    /// its run can be wrapped up and a stretch of its thinking runs. Nil
    /// otherwise, and then no row has the button.
    var wrapUp: (@MainActor () -> Void)?

    var body: some View {
        ForEach(rows) { row in
            LiveRowLine(row: row, wrapUp: wrapUp(for: row))
        }
    }

    /// The press a row is drawn with: the reply's, on a stretch of thinking
    /// that runs, and none on any other row. A settled stretch has none.
    func wrapUp(for row: LiveRow) -> (@MainActor () -> Void)? {
        row.kind == .thinking && row.state == .running ? wrapUp : nil
    }
}

/// One row, and after it the button, when it has one. The button is beside
/// the row and not in it, so VoiceOver reaches it as an element of its own
/// while the row is still one element, heard as before. Both are one line of
/// the caption font, and the button keeps its width while the row's text
/// gives way, so the line is as high with the button as without it.
struct LiveRowLine: View {
    let row: LiveRow
    let wrapUp: (@MainActor () -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            LiveRowView(row: row)
            if let wrapUp {
                WrapUpButton(press: wrapUp)
            }
        }
    }
}

/// One row of a reply being written: a mark that says its state, one line
/// of text and the detail after it, such as how long a tool took. It is one
/// line high in every state, since each mark is a symbol in the row's font
/// in a column of one width and the text never wraps, so a row that changes
/// does not move the rows around it. The state is never the colour alone:
/// each has its own mark, a failed row says "failed", and VoiceOver hears
/// the state in words, with how long it took.
///
/// A thinking row that runs counts its time up after its text, in whole
/// seconds from its first thinking text, and in minutes and seconds from a
/// minute on (`ThinkingTime`). VoiceOver hears
/// it as thinking, with its line, and never the count, which would be
/// heard again every second; once it is over it hears how long it lasted,
/// when that was a second or more.
struct LiveRowView: View {
    @ScaledMetric(relativeTo: .caption) private var markWidth: CGFloat = 14
    let row: LiveRow

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: Self.mark(for: row))
                .imageScale(.small)
                .foregroundStyle(row.state == .failed ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .frame(width: markWidth)
            Text(row.text)
                .truncationMode(.tail)
            if row.kind == .thinking, row.state == .running, let began = row.began {
                ThinkingTime(since: began)
            } else if let detail = row.detail {
                Text(detail)
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
        .accessibilityValue(row.spokenTime ?? "")
        .accessibilityIdentifier(Self.identifier(for: row.kind))
    }

    /// The mark for each state, each its own shape: a call that runs, one
    /// done, and one that failed, which is #220's warning mark.
    static func mark(for state: LiveRow.State) -> String {
        switch state {
        case .running: "circle.dotted"
        case .done: "checkmark.circle"
        case .failed: ToolCallRow.failedSymbol
        }
    }

    /// The mark a row is drawn with: its state's, but a brain for a stretch
    /// of thinking that runs, so it is told from a tool that runs by its
    /// shape. One that is over has the tick a call that is done has.
    static func mark(for row: LiveRow) -> String {
        row.kind == .thinking && row.state == .running ? thinkingSymbol : mark(for: row.state)
    }

    /// The mark of a stretch of thinking that runs.
    static let thinkingSymbol = "brain"

    /// What a walk finds a row by, by its kind.
    static func identifier(for kind: LiveRow.Kind) -> String {
        switch kind {
        case .tool: "live-tool-row"
        case .thinking: "live-thinking-row"
        }
    }
}

/// How long a stretch of thinking has gone on, counted up once a second
/// from `since`, in whole seconds, and in minutes and seconds from a minute
/// on (`LiveRow.timeShown`). The view's timeline
/// is the clock here: the rows it counts from were handed their times.
struct ThinkingTime: View {
    let since: Date

    var body: some View {
        TimelineView(.periodic(from: since, by: 1)) { context in
            Text(LiveRow.timeShown(context.date.timeIntervalSince(since)))
                .monospacedDigit()
                .fixedSize()
        }
    }
}
