import XCTest

@testable import GGChatCore

/// gglib's `thinking` event, what the model is thinking in one line, as a
/// run's reader meets it: `event: thinking` with no `id:` line and the data
/// `{"line": "…"}`, between the numbered frames (gglib's `docs/remote.md`,
/// the paragraph that begins "A run's events are read at").
///
/// The two recordings are gglib's own (mmogr/gglib#2251), copied byte for
/// byte from the gglib `scripts/gglib_files.txt` names:
/// `gglib-thinking-stream.sse` is `contracts/runs/thinking_stream.txt`, an
/// agent run's frames, and
/// `gglib-thinking-stream-chat.sse` is `contracts/runs/thinking_stream_chat.txt`,
/// a plain chat run's chunks. gglib's `gglib-proxy/src/runs/sse_tests.rs`
/// writes both with the serializer a run's events route uses, from the line
/// its `ThinkingLine` gives for the two pieces of thinking, and fails when
/// either file is not those bytes.
final class ThinkingLineWireTests: XCTestCase {
    private static let line = "Let me check the cache key first."

    private func read(_ stream: AsyncStream<RunEvent>) async -> [RunEvent] {
        var events: [RunEvent] = []
        for await event in stream { events.append(event) }
        return events
    }

    private func seqs(_ events: [RunEvent]) -> [UInt32] {
        events.compactMap { if case .frame(let seq, _) = $0 { seq } else { nil } }
    }

    private func lines(_ events: [RunEvent]) -> [String] {
        events.compactMap { if case .thinking(let line) = $0 { line } else { nil } }
    }

    /// The recording served as it is, as the events of any run at `host`.
    private func serve(_ fixture: String, at host: String) throws {
        var script = RunHub.Script(frames: [], ending: "")
        script.recorded = try Fixtures.data(fixture)
        RunHub.serve(script, at: host)
    }

    /// The recorded agent run: two frames of thinking, the line, the answer
    /// text that ends that stretch, then the run's end. The line is passed
    /// on where it came, as its own event and not a frame, and the cursor
    /// after the whole stream is 3: the line moved none.
    func testTheRecordedAgentRunsLineIsItsOwnEventAndMovesNoCursor() async throws {
        let host = "thinking-agent.runs.test"
        try serve("gglib-thinking-stream.sse", at: host)
        let events = await read(RunHub.provider(at: host).turnEvents(runID: "r1", after: 0))
        XCTAssertEqual(
            events,
            [
                .frame(seq: 1, events: [.reasoning(Self.line)]),
                .frame(seq: 2, events: [.reasoning(" It only uses the SKU.\n")]),
                .thinking(Self.line),
                .frame(seq: 3, events: [.delta("The cache key ignores the quantity.")]),
                .ended(
                    RunInfo(id: "r1", kind: .agent, status: .completed, createdAtMs: 1, finishedAtMs: 2, lastSeq: 3)),
            ])
        XCTAssertEqual(seqs(events).last, 3, "the line moved the cursor")
    }

    /// The recorded plain chat run, read as the chat route's chunks: the
    /// same three steps, the stretch ended by the chunk whose `content` has
    /// text, and the cursor at 3.
    func testTheRecordedChatRunsLineIsItsOwnEventAndMovesNoCursor() async throws {
        let host = "thinking-chat.runs.test"
        try serve("gglib-thinking-stream-chat.sse", at: host)
        let events = await read(RunHub.provider(at: host).runEvents(id: "r1", after: 0))
        XCTAssertEqual(
            events,
            [
                .frame(seq: 1, events: [.reasoning(Self.line)]),
                .frame(seq: 2, events: [.reasoning(" It only uses the SKU.\n")]),
                .thinking(Self.line),
                .frame(seq: 3, events: [.delta("The cache key ignores the quantity.")]),
                .ended(RunInfo(id: "r1", kind: .chat, status: .completed, createdAtMs: 1, finishedAtMs: 2, lastSeq: 3)),
            ])
        XCTAssertEqual(seqs(events).last, 3, "the line moved the cursor")
    }

    /// A `thinking` whose data does not read, `{}`, a line that is not
    /// text, or data that is not JSON, is passed over, and so is an event
    /// with no id whose name this build does not know: every frame around
    /// them is still passed on once, and none moves the cursor.
    func testALineThatDoesNotReadAndAnEventThisBuildDoesNotKnowArePassedOver() async throws {
        let host = "thinking-bad.runs.test"
        let frames = [
            #"{"type":"reasoning_delta","content":"Let me check the cache key first."}"#,
            #"{"type":"reasoning_delta","content":" It only uses the SKU.\n"}"#,
            #"{"type":"text_delta","content":"The cache key ignores the quantity."}"#,
        ]
        var script = RunHub.Script(frames: frames, ending: RunHub.report("r2", "completed", lastSeq: 3, kind: "agent"))
        script.beside = [
            1: "event: thinking\ndata: {}\n\nevent: thinking\ndata: {\"line\":7}\n\n",
            2: "event: thinking\ndata: not json\n\nevent: later\ndata: {\"line\":\"Later.\"}\n\n"
                + "event: thinking\ndata: {\"line\":\"B\"}\n\n",
        ]
        RunHub.serve(script, at: host)
        let events = await read(RunHub.provider(at: host).turnEvents(runID: "r2", after: 0))
        XCTAssertEqual(seqs(events), [1, 2, 3])
        XCTAssertEqual(lines(events), ["B"], "an event that does not read was passed on")
        if case .ended = events.last {} else { XCTFail("the run did not end: \(String(describing: events.last))") }
    }

    /// What one event is, by its case alone.
    private static func kind(_ event: ChatEvent) -> String {
        switch event {
        case .reasoning: "reasoning"
        case .delta: "delta"
        case .progress: "progress"
        case .usage: "usage"
        case .toolCallPiece: "toolCallPiece"
        default: "\(event)"
        }
    }

    /// A plain chat run's chunks, for what ends a stretch of thinking: a
    /// chunk whose delta has a piece of a tool call in `tool_calls` says
    /// that one came, and nothing of the call is read. A role chunk, a
    /// progress chunk with `choices` or without, a `content` that is empty
    /// or null, a usage chunk and an empty `tool_calls` say nothing that
    /// would. No recording here has a tool call's chunk or a role chunk, so
    /// those shapes are gglib's own frames, `llama_frame_at` in
    /// `gglib-proxy/src/llama_frame_fixtures.rs` at 24baf057; the rest are
    /// from `gglib-stream-reasoning.sse` and `gglib-thinking-stream-chat.sse`.
    func testAChunkWithAPieceOfAToolCallSaysOneCameAndNothingElseDoes() async throws {
        let host = "thinking-chunks.runs.test"
        func chunk(_ delta: String) -> String {
            #"{"choices":[{"delta":\#(delta),"finish_reason":null,"index":0}],"created":1,"id":"chatcmpl-1","#
                + #""model":"m","object":"chat.completion.chunk"}"#
        }
        let progress = #""prompt_progress":{"cache":42,"processed":53,"time_ms":459,"total":57}"#
        let frames = [
            chunk(#"{"reasoning_content":"Let me check the cache key first."}"#),
            chunk(#"{"role":"assistant"}"#),
            #"{"created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk",\#(progress)}"#,
            #"{"choices":[{"delta":{"role":"assistant","content":null},"finish_reason":null,"index":0}],"#
                + #""created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk",\#(progress)}"#,
            chunk(#"{"content":""}"#),
            chunk(#"{"content":null}"#),
            #"{"choices":[],"created":1,"id":"chatcmpl-1","model":"m","object":"chat.completion.chunk","#
                + #""usage":{"completion_tokens":28,"prompt_tokens":57,"total_tokens":85}}"#,
            chunk(
                #"{"tool_calls":[{"index":0,"id":"call_1","type":"function","#
                    + #""function":{"name":"builtin_read_file","arguments":""}}]}"#),
            chunk(#"{"tool_calls":[{"index":0,"function":{"arguments":"{\"path\""}}]}"#),
            chunk(#"{"tool_calls":[]}"#),
        ]
        RunHub.serve(RunHub.Script(frames: frames, ending: RunHub.report("r3", "completed", lastSeq: 10)), at: host)
        let events = await read(RunHub.provider(at: host).runEvents(id: "r3", after: 0))
        XCTAssertEqual(seqs(events), Array(1...10), "a chunk was not read")
        let read = events.compactMap { event -> [String]? in
            guard case .frame(_, let chat) = event else { return nil }
            return chat.map(Self.kind)
        }
        XCTAssertEqual(
            read,
            [
                ["reasoning"], [], ["progress"], ["progress"], [], [], ["usage"], ["toolCallPiece"],
                ["toolCallPiece"], [],
            ])
    }
}
