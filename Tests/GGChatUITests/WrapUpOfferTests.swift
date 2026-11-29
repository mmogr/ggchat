import GGChatCore
import XCTest

@testable import GGChatUI

/// When a reply offers "Wrap up thinking", on both doors, a reply kept here
/// and a turn on one of the Mac's chats: while its run can be wrapped up and
/// a stretch of its thinking runs, from the first thinking text with text
/// until answer text with text, a tool line, a chunk's piece of a call or
/// the reply's end, and again on the next stretch. gglib's line, its mark,
/// the prompt's progress, a role chunk and a usage frame change nothing of
/// it. Every frame is read by the decoder a run's reader uses, in the
/// shapes of the recordings `ThinkingRowTests` names.
@MainActor
final class WrapUpOfferTests: XCTestCase {
    private typealias Rows = ThinkingRowTests
    private static let mark = #"{"type":"thinking_wrapped_up"}"#

    /// What the reply offers before any event, then after each step, the
    /// same on both doors: a step is the events of one frame, or gglib's
    /// line when it is `.line`.
    private enum Step {
        case frame([ChatEvent])
        case line(String)
    }

    private func offered(_ steps: [Step], canWrapUp: Bool = true) -> [Bool] {
        let model = AppModel(
            store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(),
            registry: LoopbackProviderRegistry(), now: { Rows.start })
        let kept = LiveReply(conversationID: UUID(), continuingMessageID: nil)
        let turn = HubLiveReply(providerID: UUID(), chatID: 12, runID: "r", question: nil)
        kept.canWrapUp = canWrapUp
        turn.canWrapUp = canWrapUp
        var keptSaid = [kept.offersWrapUp]
        var turnSaid = [turn.offersWrapUp]
        for step in steps {
            switch step {
            case .frame(let events):
                for event in events {
                    model.apply(event, to: kept)
                    turn.apply(event, at: Rows.start)
                }
            case .line(let line):
                kept.liveRows.say(line)
                turn.liveRows.say(line)
            }
            keptSaid.append(kept.offersWrapUp)
            turnSaid.append(turn.offersWrapUp)
        }
        XCTAssertEqual(keptSaid, turnSaid, "the two doors offer it differently")
        return keptSaid
    }

    private func agent(_ data: String) -> Step { .frame(Rows.agent(data)) }
    private func chunk(_ delta: String) -> Step { .frame(Rows.chunk(Rows.delta(delta))) }

    /// Not before any thinking text, not on empty thinking text, and from
    /// the first thinking text that has text.
    func testOfferedFromTheFirstThinkingTextWithText() {
        let progress = #"{"type":"prompt_progress","processed":57,"total":57,"cached":42,"time_ms":587}"#
        let empty = #"{"type":"reasoning_delta","content":""}"#
        XCTAssertEqual(
            offered([agent(progress), agent(empty), agent(Rows.reasoning)]), [false, false, false, true])
        XCTAssertEqual(
            offered([chunk(#"{"reasoning_content":""}"#), chunk(#"{"reasoning_content":"Hmm."}"#)]),
            [false, false, true])
    }

    /// Withdrawn by answer text that has text, and not by empty answer text.
    func testWithdrawnByAnswerTextWithTextAlone() {
        let empty = #"{"type":"text_delta","content":""}"#
        XCTAssertEqual(
            offered([agent(Rows.reasoning), agent(empty), agent(Rows.answer)]), [false, true, true, false])
        XCTAssertEqual(
            offered([
                chunk(#"{"reasoning_content":"Hmm."}"#), chunk(#"{"content":""}"#), chunk(#"{"content":"Hi."}"#),
            ]),
            [false, true, true, false])
    }

    /// Withdrawn by a tool line: a call the model is still writing, and a
    /// call the loop starts.
    func testWithdrawnByACallBeingWrittenAndByACall() {
        let writing =
            #"{"type":"tool_call_writing","tool_name":"builtin:generate_image","display_name":"Generate Image","#
            + #""tokens":512}"#
        XCTAssertEqual(offered([agent(Rows.reasoning), agent(writing)]), [false, true, false])
        XCTAssertEqual(offered([agent(Rows.reasoning), agent(Rows.callStart)]), [false, true, false])
    }

    /// Withdrawn by a chunk's piece of a tool call.
    func testWithdrawnByAChunksPieceOfACall() {
        let call =
            #"{"tool_calls":[{"index":0,"id":"call_1","type":"function","#
            + #""function":{"name":"builtin_read_file","arguments":""}}]}"#
        XCTAssertEqual(
            offered([chunk(#"{"reasoning_content":"Hmm."}"#), chunk(call)]), [false, true, false])
    }

    /// Back when the model thinks again after a call, on the next row: the
    /// settled row has none, the new one has it.
    func testBackOnTheNextStretchAndNotOnTheSettledOne() {
        XCTAssertEqual(
            offered([
                agent(Rows.reasoning), agent(Rows.callStart), agent(Rows.callComplete), agent(Rows.reasoning),
            ]),
            [false, true, false, false, true])
        var rows = LiveRows()
        for data in [Rows.reasoning, Rows.callStart, Rows.callComplete, Rows.reasoning] {
            for event in Rows.agent(data) { rows.take(event, at: Rows.start) }
        }
        let view = LiveRowsView(rows: rows.rows, wrapUp: {})
        XCTAssertEqual(rows.rows.map { view.wrapUp(for: $0) != nil }, [false, false, true])
        XCTAssertEqual(rows.rows.map(\.kind), [.thinking, .tool, .thinking])
    }

    /// gglib's line coming or changing neither offers it nor withdraws it.
    func testGglibsLineNeitherOffersNorWithdrawsIt() {
        XCTAssertEqual(
            offered([.line(Rows.line), agent(Rows.reasoning), .line(Rows.line), .line("And then.")]),
            [false, false, true, true, true])
    }

    /// The prompt's progress, a role chunk and a usage frame neither offer
    /// it nor withdraw it, and nor does the loop's turn ending.
    func testProgressARoleChunkAndAUsageFrameChangeNothing() {
        let progress = #"{"type":"prompt_progress","processed":57,"total":57,"cached":42,"time_ms":587}"#
        let usage =
            #"{"type":"turn_usage","prompt_tokens":812,"completion_tokens":12,"duration_ms":900,"#
            + #""finish_reason":"stop","context_size":8192}"#
        let counted = Step.frame(
            Rows.chunk(
                #"{"choices":[],"created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk","#
                    + #""usage":{"completion_tokens":28,"prompt_tokens":57,"total_tokens":85}}"#))
        XCTAssertEqual(
            offered([
                chunk(#"{"role":"assistant"}"#), agent(progress), agent(Rows.reasoning), agent(progress),
                chunk(#"{"role":"assistant"}"#), agent(usage), counted,
            ]),
            [false, false, false, true, true, true, true, true])
    }

    /// The mark withdraws nothing: offered before it and after it, until
    /// answer text.
    func testTheMarkWithdrawsNothing() {
        XCTAssertEqual(
            offered([
                agent(Self.mark), agent(Rows.reasoning), agent(Self.mark), agent(Rows.reasoning), agent(Rows.answer),
            ]),
            [false, false, true, true, true, false])
    }

    /// A run that cannot be wrapped up offers it never, whatever it streams:
    /// a gglib from before the press, which leaves `can_wrap_up` out, and one
    /// that says false.
    func testARunThatCannotBeWrappedUpNeverOffersIt() {
        let steps = [agent(Rows.reasoning), .line(Rows.line), agent(Self.mark), agent(Rows.reasoning)]
        XCTAssertEqual(offered(steps, canWrapUp: false), [false, false, false, false, false])
    }

    /// gglib's two recordings, read by the run's reader and taken as both
    /// doors take a run's events: not before 1, offered after 1, still
    /// after 3, the mark, and withdrawn at 4, the answer text.
    func testBothRecordedStreamsOfferItFromOneToTheAnswer() async throws {
        let recordings = [
            ("gglib-thinking-wrapped-up.sse", RunFrames.agent), ("gglib-thinking-wrapped-up-chat.sse", .openai),
        ]
        for (fixture, frames) in recordings {
            let provider = RecordedRun.provider(
                serving: try RecordedRun.fixture(fixture), at: "\(frames).recorded.wrapped.test")
            var steps: [Step] = []
            var seqs: [String] = ["-"]
            for await event in provider.runEvents(id: "r1", after: 0, frames: frames) {
                switch event {
                case .frame(let seq, let events):
                    steps.append(.frame(events))
                    seqs.append("\(seq)")
                case .thinking(let line):
                    steps.append(.line(line))
                    seqs.append("line")
                case .ended: break
                default: XCTFail("\(fixture) read as \(event)")
                }
            }
            XCTAssertEqual(seqs, ["-", "1", "2", "line", "3", "4"], fixture)
            XCTAssertEqual(offered(steps), [false, true, true, true, true, false], fixture)
        }
    }
}
