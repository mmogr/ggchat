import XCTest

@testable import GGChatUI

/// The stretches of a reply's thinking as rows of its live list, the lines
/// that must not show on them, and their time, which the list is handed
/// with each event and never reads from a clock. Frames are read by the
/// decoder the run's reader uses, as in `ThinkingRowTests`.
@MainActor
final class ThinkingStretchTests: XCTestCase {
    private typealias Rows = ThinkingRowTests

    private static func thought(_ text: String) -> String {
        #"{"type":"reasoning_delta","content":"\#(text)"}"#
    }

    private func take(_ frame: String, into rows: inout LiveRows, after seconds: TimeInterval = 0) {
        for event in Rows.agent(frame) { rows.take(event, at: Rows.start + seconds) }
    }

    /// Thinking after answer text is a new row below the first, which is
    /// settled, does not hold its line, and kept its id and its place.
    func testThinkingAfterAnswerTextIsASecondRowBelowTheFirst() {
        var rows = LiveRows()
        take(Self.thought("First."), into: &rows)
        rows.say("A")
        take(Rows.answer, into: &rows)
        take(Self.thought("Then."), into: &rows)
        rows.say("B")
        XCTAssertEqual(
            Rows.shown(rows.rows), ["0 thinking Thought | done | -", "1 thinking B | running | -"])
    }

    /// An agent run's second step: thinking, a call and its end, thinking
    /// again, in order, the first stretch settled by the call.
    func testASecondStepsThinkingComesAfterTheToolRow() {
        var rows = LiveRows()
        take(Self.thought("First."), into: &rows)
        take(Rows.callStart, into: &rows)
        take(Rows.callComplete, into: &rows)
        take(Self.thought("Then."), into: &rows)
        rows.say("B")
        XCTAssertEqual(
            Rows.shown(rows.rows),
            [
                "0 thinking Thought | done | -", "1 tool Read File: Cargo.lock | done | 3ms",
                "2 thinking B | running | -",
            ])
    }

    /// Two lines in one stretch change one row in place.
    func testTwoLinesInOneStretchChangeOneRowInPlace() {
        var rows = LiveRows()
        take(Self.thought("First."), into: &rows)
        rows.say("A")
        XCTAssertEqual(Rows.shown(rows.rows), ["0 thinking A | running | -"])
        take(Self.thought(" More."), into: &rows)
        rows.say("B")
        XCTAssertEqual(Rows.shown(rows.rows), ["0 thinking B | running | -"])
    }

    /// A line that comes while no stretch runs, before any thinking text or
    /// after a stretch is over, is dropped: no row is made from it, and a
    /// settled row is given none.
    func testALineWithNoStretchRunningIsDropped() {
        var rows = LiveRows()
        rows.say("Early.")
        XCTAssertEqual(rows.rows, [], "a line made a row")
        take(Self.thought("First."), into: &rows)
        take(Rows.answer, into: &rows)
        rows.say("Late.")
        XCTAssertEqual(Rows.shown(rows.rows), ["0 thinking Thought | done | -"])
    }

    /// A line with no text is no line: the row says the plain word, never
    /// an empty text, and keeps a line it already shows.
    func testALineWithNoTextIsNoLine() {
        var rows = LiveRows()
        take(Self.thought("First."), into: &rows)
        rows.say("")
        XCTAssertEqual(Rows.shown(rows.rows), ["0 thinking Thinking | running | -"])
        rows.say("A")
        rows.say("")
        XCTAssertEqual(Rows.shown(rows.rows), ["0 thinking A | running | -"])
    }

    /// The time a stretch settles to is from its first thinking text to its
    /// last, not to what ended it, in whole seconds.
    func testTheTimeIsFromTheFirstThinkingTextToTheLastInWholeSeconds() {
        var rows = LiveRows()
        take(Self.thought("First."), into: &rows)
        take(Self.thought(" More."), into: &rows, after: 3)
        take(Rows.answer, into: &rows, after: 10)
        XCTAssertEqual(rows.rows.first?.detail, "3s")
        XCTAssertEqual(rows.rows.first?.spokenTime, "3 seconds")

        var whole = LiveRows()
        take(Self.thought("First."), into: &whole)
        take(Self.thought(" More."), into: &whole, after: 3.9)
        whole.end()
        XCTAssertEqual(whole.rows.first?.detail, "3s", "the time was not cut to whole seconds")
        XCTAssertEqual([0.4, 1, 59.99, -2].map(LiveRow.timeShown), ["0s", "1s", "59s", "0s"])
        XCTAssertEqual([1, 2.5].map(LiveRow.timeSpoken), ["1 second", "2 seconds"])
    }

    /// A stretch that lasted under one whole second settles with no time,
    /// shown or spoken, so a stretch read all at once is "Thought" and
    /// never "Thought 0s". From one second it has its time. The count that
    /// runs is the view's and still starts at "0s".
    func testAStretchUnderOneSecondSettlesWithNoTime() {
        var burst = LiveRows()
        take(Self.thought("First."), into: &burst)
        take(Self.thought(" More."), into: &burst)
        take(Rows.answer, into: &burst, after: 30)
        XCTAssertEqual(Rows.shown(burst.rows), ["0 thinking Thought | done | -"])
        XCTAssertNil(burst.rows.first?.spokenTime, "VoiceOver heard a time of no seconds")

        var under = LiveRows()
        take(Self.thought("First."), into: &under)
        take(Self.thought(" More."), into: &under, after: 0.99)
        under.end()
        XCTAssertNil(under.rows.first?.detail)
        XCTAssertNil(under.rows.first?.spokenTime)

        var one = LiveRows()
        take(Self.thought("First."), into: &one)
        take(Self.thought(" More."), into: &one, after: 1)
        one.end()
        XCTAssertEqual(one.rows.first?.detail, "1s")
        XCTAssertEqual(one.rows.first?.spokenTime, "1 second")
    }

    /// From a minute on the time is in minutes and seconds, the seconds in
    /// two digits, on the row that counts as on the one that has settled,
    /// and VoiceOver hears it in the same parts. There are no hours.
    func testATimeOfAMinuteOrMoreIsInMinutesAndSeconds() {
        XCTAssertEqual(
            [60, 61, 119, 184.7, 600, 3_725].map(LiveRow.timeShown),
            ["1m 00s", "1m 01s", "1m 59s", "3m 04s", "10m 00s", "62m 05s"])
        XCTAssertEqual(
            [60, 61, 119, 120, 184.7, 3_725].map(LiveRow.timeSpoken),
            [
                "1 minute", "1 minute 1 second", "1 minute 59 seconds", "2 minutes", "3 minutes 4 seconds",
                "62 minutes 5 seconds",
            ])

        var rows = LiveRows()
        take(Self.thought("First."), into: &rows)
        take(Self.thought(" More."), into: &rows, after: 184)
        take(Rows.answer, into: &rows, after: 190)
        XCTAssertEqual(rows.rows.first?.detail, "3m 04s")
        XCTAssertEqual(rows.rows.first?.spokenTime, "3 minutes 4 seconds")
    }

    /// While a stretch runs its row holds when its first thinking text came,
    /// which the view counts up from, and when its last did, and nothing
    /// after the text: the count is the view's.
    func testWhileItRunsTheRowHoldsWhenItsThinkingBegan() {
        var rows = LiveRows()
        take(Self.thought("First."), into: &rows, after: 5)
        take(Self.thought(" More."), into: &rows, after: 8)
        let row = rows.rows.first
        XCTAssertEqual(row?.began, Rows.start + 5)
        XCTAssertEqual(row?.lastThought, Rows.start + 8)
        XCTAssertNil(row?.detail, "a running row was given a time of its own")
        XCTAssertNil(row?.spokenTime, "a time that counts was given to VoiceOver")
    }
}
