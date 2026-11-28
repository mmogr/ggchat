import XCTest

@testable import GGChatCore
@testable import GGChatUI

/// A stretch of the model's thinking is a row in a live reply's list
/// (`LiveRows`): added at its first thinking text, showing gglib's line in
/// place as each comes, and settled, its line gone, with how long it
/// thought, on the frame that starts answer text or a tool call and at the
/// reply's end, as gglib's `docs/remote.md` has it (the paragraph that
/// begins "A run's events are read at"). Every frame here is read by the
/// decoder the run's reader uses. Their shapes are those of the recordings
/// in `GGChatCoreTests/Fixtures`: `gglib-agent-run-events.jsonl`,
/// `gglib-tool-progress.json` and the two thinking streams for an agent
/// run's, `gglib-stream-reasoning.sse` for a chunk's, and
/// `ToolCallWritingWireTests`'s for a call being written. No recording
/// holds a chunk with a tool call or a role chunk; those are gglib's own
/// frames, `llama_frame_at` in `gglib-proxy/src/llama_frame_fixtures.rs`.
@MainActor
final class ThinkingRowTests: XCTestCase {
    static let start = Date(timeIntervalSince1970: 1_700_000_000)
    static let line = "Let me check the cache key first."

    static let reasoning = #"{"type":"reasoning_delta","content":"Let me check the cache key first."}"#
    static let answer = #"{"type":"text_delta","content":"The cache key ignores the quantity."}"#
    static let callStart =
        #"{"type":"tool_call_start","tool_call":{"id":"c1","name":"builtin_read_file","#
        + #""arguments":{"path":"Cargo.lock"}},"display_name":"Read File","args_summary":"Cargo.lock"}"#
    static let callComplete =
        #"{"type":"tool_call_complete","tool_name":"builtin_read_file","result":{"tool_call_id":"c1","#
        + #""content":"version = 3","success":true},"wait_ms":0,"execute_duration_ms":3,"#
        + #""display_name":"Read File","duration_display":"3ms"}"#

    /// What an agent run's frame means, as the run's reader reads it.
    static func agent(_ data: String) -> [ChatEvent] {
        OpenAICompatibleProvider.agentEvents(SSEEvent(data: data))
    }

    /// What a chat run's chunk means, as the run's reader reads it.
    static func chunk(_ data: String) -> [ChatEvent] {
        var reply = ReplyState()
        reply.yieldsUsage = true
        let reader = OpenAICompatibleProvider(baseURL: URL(string: "http://chunks.thinking.test/v1")!)
        guard case .yield(let events) = reader.read(SSEEvent(data: data), into: &reply) else { return [] }
        return events
    }

    /// A chunk of the chat route's with this delta.
    static func delta(_ delta: String) -> String {
        #"{"choices":[{"delta":\#(delta),"finish_reason":null,"index":0}],"created":1,"id":"chatcmpl-1","#
            + #""model":"m","object":"chat.completion.chunk"}"#
    }

    /// A row as one line to compare: its place, its kind, its text, its
    /// state and its detail.
    static func shown(_ rows: [LiveRow]) -> [String] {
        rows.map { "\($0.id) \($0.kind) \($0.text) | \($0.state) | \($0.detail ?? "-")" }
    }

    static let live = "0 thinking \(line) | running | -"
    static let settled = "0 thinking Thought | done | 0s"

    /// A list with a stretch of thinking running and gglib's line on it.
    private func thinking() -> LiveRows {
        var rows = LiveRows()
        for event in Self.agent(Self.reasoning) { rows.take(event, at: Self.start) }
        rows.say(Self.line)
        XCTAssertEqual(Self.shown(rows.rows), [Self.live])
        return rows
    }

    private func take(_ frames: [ChatEvent], into rows: inout LiveRows, at time: Date = start) {
        for event in frames { rows.take(event, at: time) }
    }

    /// gglib's two recordings, read by the run's reader and taken as both
    /// doors take a run's events: one row, its line shown in place, the row
    /// keeping its id and its place, then settled with its line gone by
    /// the frame whose answer text has text, and the cursor at 3, the line
    /// having moved none. The time is from the first thinking text, at
    /// frame 1, to the last, at frame 2.
    func testTheRecordedRunsShowOneRowWhoseLineChangesInPlaceThenSettles() async throws {
        let recordings = [("gglib-thinking-stream.sse", RunFrames.agent), ("gglib-thinking-stream-chat.sse", .openai)]
        for (fixture, frames) in recordings {
            let host = "\(frames).recorded.thinking.test"
            let provider = RecordedRun.provider(serving: try RecordedRun.fixture(fixture), at: host)
            var rows = LiveRows()
            var steps: [[String]] = []
            var cursor: UInt32 = 0
            for await event in provider.runEvents(id: "r1", after: 0, frames: frames) {
                switch event {
                case .frame(let seq, let events):
                    take(events, into: &rows, at: Self.start + TimeInterval(seq))
                    cursor = seq
                case .thinking(let line): rows.say(line)
                case .ended: rows.end()
                default: XCTFail("\(fixture) read as \(event)")
                }
                steps.append(Self.shown(rows.rows))
            }
            let running = "0 thinking Thinking | running | -"
            let over = "0 thinking Thought | done | 1s"
            XCTAssertEqual(steps, [[running], [running], [Self.live], [over], [over]], fixture)
            XCTAssertEqual(cursor, 3, fixture)
        }
    }

    /// A call the model starts writing ends the stretch: the row settles
    /// when the writing line comes, and the call's row comes after it.
    func testACallBeingWrittenEndsTheStretchAndItsRowComesAfter() {
        var rows = thinking()
        let writing =
            #"{"type":"tool_call_writing","tool_name":"builtin:generate_image","display_name":"Generate Image","#
            + #""tokens":512}"#
        take(Self.agent(writing), into: &rows)
        XCTAssertEqual(
            Self.shown(rows.rows),
            [Self.settled, "1 tool Writing Generate Image\u{2026} 512 tokens | running | -"])
    }

    /// A call the loop starts ends the stretch.
    func testACallStartingEndsTheStretch() {
        var rows = thinking()
        take(Self.agent(Self.callStart), into: &rows)
        XCTAssertEqual(Self.shown(rows.rows), [Self.settled, "1 tool Read File: Cargo.lock | running | -"])
    }

    /// Answer text that is empty ends nothing and the line stays; answer
    /// text with text ends the stretch.
    func testOnlyAnswerTextWithTextEndsTheStretch() {
        var rows = thinking()
        take(Self.agent(#"{"type":"text_delta","content":""}"#), into: &rows)
        XCTAssertEqual(Self.shown(rows.rows), [Self.live], "empty answer text ended the stretch")
        take(Self.agent(Self.answer), into: &rows)
        XCTAssertEqual(Self.shown(rows.rows), [Self.settled])
    }

    /// The prompt being read, a tool's progress, a wait, a model call's
    /// counts and the loop's turn ending end nothing.
    func testProgressAWaitTheCountsAndTheLoopsTurnEndNothing() {
        var rows = thinking()
        let frames = [
            #"{"type":"prompt_progress","processed":57,"total":57,"cached":42,"time_ms":587}"#,
            #"{"position":1,"stage":"queued","tool_call_id":"call_1","type":"tool_progress"}"#,
            #"{"position":1,"reason":"image_render","step":12,"total":20,"type":"waiting"}"#,
            #"{"type":"turn_usage","prompt_tokens":812,"completion_tokens":12,"duration_ms":900,"#
                + #""finish_reason":"stop","context_size":8192}"#,
            #"{"type":"iteration_complete","iteration":1,"tool_calls":1}"#,
        ]
        // All but the turn's end are read as something, so the row sees them.
        XCTAssertEqual(frames.map { Self.agent($0).isEmpty }, [false, false, false, false, true])
        for frame in frames {
            take(Self.agent(frame), into: &rows)
            XCTAssertEqual(Self.shown(rows.rows), [Self.live], frame)
        }
    }

    /// A chunk whose delta has a piece of a tool call ends the stretch.
    func testAChunksPieceOfAToolCallEndsTheStretch() {
        var rows = LiveRows()
        take(Self.chunk(Self.delta(#"{"reasoning_content":"Let me check the cache key first."}"#)), into: &rows)
        rows.say(Self.line)
        XCTAssertEqual(Self.shown(rows.rows), [Self.live])
        let call =
            #"{"tool_calls":[{"index":0,"id":"call_1","type":"function","#
            + #""function":{"name":"builtin_read_file","arguments":""}}]}"#
        take(Self.chunk(Self.delta(call)), into: &rows)
        XCTAssertEqual(Self.shown(rows.rows), [Self.settled])
    }

    /// A role chunk, a progress chunk with `choices` or without, a
    /// `content` that is empty or null, and a usage chunk end nothing.
    func testARoleChunkAProgressChunkEmptyContentAndUsageEndNothing() {
        var rows = LiveRows()
        take(Self.chunk(Self.delta(#"{"reasoning_content":"Let me check the cache key first."}"#)), into: &rows)
        rows.say(Self.line)
        let progress = #""prompt_progress":{"cache":42,"processed":53,"time_ms":459,"total":57}"#
        let chunks = [
            Self.delta(#"{"role":"assistant"}"#),
            #"{"created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk",\#(progress)}"#,
            #"{"choices":[{"delta":{"role":"assistant","content":null},"finish_reason":null,"index":0}],"#
                + #""created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk",\#(progress)}"#,
            Self.delta(#"{"content":""}"#), Self.delta(#"{"content":null}"#),
            #"{"choices":[],"created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk","#
                + #""usage":{"completion_tokens":28,"prompt_tokens":57,"total_tokens":85}}"#,
        ]
        for chunk in chunks {
            take(Self.chunk(chunk), into: &rows)
            XCTAssertEqual(Self.shown(rows.rows), [Self.live], chunk)
        }
    }

    /// The reply's end settles the stretch, its line gone.
    func testTheRepliesEndSettlesTheStretch() {
        var rows = thinking()
        rows.end()
        XCTAssertEqual(Self.shown(rows.rows), [Self.settled])
    }
}
