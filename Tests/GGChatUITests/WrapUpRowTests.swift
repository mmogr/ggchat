import GGChatCore
import XCTest

@testable import GGChatUI

/// What gglib's mark that it took a press of wrap-up does to a reply's live
/// rows: nothing. The stretch of thinking it falls in goes on until answer
/// text or a tool call ends it, as gglib's rule has it (`docs/remote.md`,
/// the paragraph that begins "A run's events are read at"). Every frame
/// here is read by the decoder a run's reader uses, in the shapes of
/// gglib's recordings (`gglib-thinking-wrapped-up.sse` and its chat twin).
@MainActor
final class WrapUpRowTests: XCTestCase {
    private static let start = ThinkingRowTests.start
    private static let mark = #"{"type":"thinking_wrapped_up"}"#
    private static let reasoning = ThinkingRowTests.reasoning

    private func take(_ frames: [String], into rows: inout LiveRows) {
        for frame in frames {
            let events: [ChatEvent] = ThinkingRowTests.agent(frame)
            for event in events { rows.take(event, at: Self.start) }
        }
    }

    /// Thinking, the mark, then more thinking: one thinking row, still
    /// running, and the mark is no row of its own.
    func testTheMarkSettlesNoRow() {
        var rows = LiveRows()
        take([Self.reasoning, Self.mark], into: &rows)
        XCTAssertEqual(ThinkingRowTests.shown(rows.rows), ["0 thinking Thinking | running | -"])
        take([Self.reasoning], into: &rows)
        XCTAssertEqual(ThinkingRowTests.shown(rows.rows), ["0 thinking Thinking | running | -"])
        take([ThinkingRowTests.answer], into: &rows)
        XCTAssertEqual(ThinkingRowTests.shown(rows.rows), ["0 thinking Thought | done | -"])
    }
}
