import XCTest

@testable import GGChatCore

/// gglib's `thinking` event, what the model is thinking in one line, as a
/// run's reader meets it: `event: thinking` with no `id:` line and the data
/// `{"line": "…"}`, between the numbered frames (gglib's `docs/remote.md`,
/// the paragraph that begins "A run's events are read at").
///
/// The two recordings are gglib's own, at 24baf057 (mmogr/gglib#2251),
/// copied byte for byte: `gglib-thinking-stream.sse` is
/// `contracts/runs/thinking_stream.txt`, an agent run's frames, and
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

    /// The recording served as it is, as the events of the run `id`.
    private func serve(_ fixture: String, _ id: String, at host: String) throws {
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
        try serve("gglib-thinking-stream.sse", "r1", at: host)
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
        try serve("gglib-thinking-stream-chat.sse", "r1", at: host)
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
}
