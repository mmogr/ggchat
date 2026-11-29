import XCTest

@testable import GGChatCore

/// gglib's mark that it took a press of "Wrap up thinking",
/// `{"type":"thinking_wrapped_up"}`, as a run's reader meets it: numbered
/// like any other of the run's events and the same on both kinds of run,
/// among a plain chat run's chunks too (gglib's `docs/remote.md` at
/// ce7c3da7, the two paragraphs on wrap-up).
///
/// The two recordings are gglib's own, copied byte for byte from the gglib
/// `scripts/gglib_files.txt` names:
/// `gglib-thinking-wrapped-up.sse` is `contracts/runs/thinking_wrapped_up.txt`,
/// an agent run's frames, and `gglib-thinking-wrapped-up-chat.sse` is
/// `contracts/runs/thinking_wrapped_up_chat.txt`, a plain chat run's chunks.
final class WrapUpMarkWireTests: XCTestCase {
    private static let line = "Let me check the cache key first."

    private func read(_ stream: AsyncStream<RunEvent>) async -> [RunEvent] {
        var events: [RunEvent] = []
        for await event in stream { events.append(event) }
        return events
    }

    /// The recording served as it is, as the events of any run at `host`.
    private func serve(_ fixture: String, at host: String) throws {
        var script = RunHub.Script(frames: [], ending: "")
        script.recorded = try Fixtures.data(fixture)
        RunHub.serve(script, at: host)
    }

    /// What either recording reads as, its last report aside: two frames
    /// of thinking, the line, the mark as an event of its own at 3, then
    /// the answer text at 4.
    private static let steps: [RunEvent] = [
        .frame(seq: 1, events: [.reasoning(line)]),
        .frame(seq: 2, events: [.reasoning(" It only uses the SKU.\n")]),
        .thinking(line),
        .frame(seq: 3, events: [.thinkingWrappedUp]),
        .frame(seq: 4, events: [.delta("The cache key ignores the quantity.")]),
    ]

    /// The recorded agent run, read as an agent's events.
    func testTheRecordedAgentRunReadsTheMarkAsAnEventOfItsOwn() async throws {
        let host = "wrapped-agent.runs.test"
        try serve("gglib-thinking-wrapped-up.sse", at: host)
        let events = await read(RunHub.provider(at: host).turnEvents(runID: "r1", after: 0))
        let end = RunInfo(
            id: "r1", kind: .agent, status: .completed, createdAtMs: 1, finishedAtMs: 2, lastSeq: 4, frames: .agent)
        XCTAssertEqual(events, Self.steps + [.ended(end)])
    }

    /// The recorded plain chat run, read as the chat route's chunks: the
    /// same, the mark read ahead of the chunk reader, which reads it as
    /// nothing.
    func testTheRecordedChatRunReadsTheMarkAheadOfTheChunkReader() async throws {
        let host = "wrapped-chat.runs.test"
        try serve("gglib-thinking-wrapped-up-chat.sse", at: host)
        let events = await read(RunHub.provider(at: host).runEvents(id: "r1", after: 0))
        let end = RunInfo(id: "r1", kind: .chat, status: .completed, createdAtMs: 1, finishedAtMs: 2, lastSeq: 4)
        XCTAssertEqual(events, Self.steps + [.ended(end)])

        // Only the mark is read ahead: every chunk of the recording is the
        // chunk reader's.
        let text = String(decoding: try Fixtures.data("gglib-thinking-wrapped-up-chat.sse"), as: UTF8.self)
        let numbered = text.components(separatedBy: "\n\n").filter { $0.hasPrefix("id: ") }.map { block in
            String(block.split(separator: "\n")[1].dropFirst("data: ".count))
        }
        XCTAssertEqual(numbered.count, 4)
        XCTAssertEqual(
            numbered.map { OpenAICompatibleProvider.wrapUpMark(SSEEvent(data: $0)) },
            [nil, nil, [.thinkingWrappedUp], nil])
    }

    /// The cursor moves to the mark's number with it: a reading that drops
    /// right after the mark reads on from 3, and the mark is not read twice.
    func testTheCursorMovesWithTheMarkAndAReadOnDoesNotReadItTwice() async throws {
        let host = "wrapped-cut.runs.test"
        let frames = [
            #"{"type":"reasoning_delta","content":"Let me check."}"#, #"{"type":"thinking_wrapped_up"}"#,
            #"{"type":"text_delta","content":"Done."}"#,
        ]
        let script = RunHub.Script(
            frames: frames, ending: RunHub.report("r3", "completed", lastSeq: 3, kind: "agent"))
        RunHub.serve(script, at: host)
        let whole = String(decoding: RunHub.eventsBody(script, after: 0), as: UTF8.self)
        let mark = try XCTUnwrap(whole.range(of: "id: 2\ndata: \(frames[1])\n\n"))
        RunHub.cut(at: whole.utf8.distance(from: whole.startIndex, to: mark.upperBound), at: host)
        let provider = RunHub.provider(at: host)

        let first = await read(provider.turnEvents(runID: "r3", after: 0))
        XCTAssertEqual(
            first,
            [
                .frame(seq: 1, events: [.reasoning("Let me check.")]), .frame(seq: 2, events: [.thinkingWrappedUp]),
                .dropped(nil),
            ])
        let again = await read(provider.turnEvents(runID: "r3", after: 2))
        XCTAssertEqual(again.first, .frame(seq: 3, events: [.delta("Done.")]))
        XCTAssertFalse(again.contains(.frame(seq: 2, events: [.thinkingWrappedUp])), "the mark was read twice")
        let afters = RunHub.requests(at: host).compactMap { request in
            URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first?.value
        }
        XCTAssertEqual(afters, ["0", "2"])
    }

    /// The chat route never yields the mark: its reader takes the same
    /// bytes for a chunk with nothing in it.
    func testTheChatRouteNeverYieldsTheMark() {
        var reply = ReplyState()
        let reader = OpenAICompatibleProvider(baseURL: URL(string: "http://chat-route.wrapped.test/v1")!)
        guard case .yield(let events) = reader.read(SSEEvent(data: #"{"type":"thinking_wrapped_up"}"#), into: &reply)
        else { return XCTFail("the chat route did not read the bytes as a chunk") }
        XCTAssertEqual(events, [])
    }

    /// An agent event whose type this build does not know still reads as
    /// nothing, beside the mark, which now reads.
    func testAnAgentEventOfATypeThisBuildDoesNotKnowStillReadsAsNothing() {
        let agent = { (data: String) in OpenAICompatibleProvider.agentEvents(SSEEvent(data: data)) }
        XCTAssertEqual(agent(#"{"type":"thinking_wrapped_up"}"#), [.thinkingWrappedUp])
        XCTAssertEqual(agent(#"{"type":"thinking_wrapped_up_later"}"#), [])
        XCTAssertEqual(agent(#"{"type":"iteration_complete","iteration":1,"tool_calls":1}"#), [])
    }
}
