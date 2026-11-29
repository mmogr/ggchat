import XCTest

@testable import GGChatCore

/// The frames a picture being drawn sends, as gglib records them in
/// `contracts/runs/tool_progress.json` (copied here byte for byte as
/// `gglib-tool-progress.json`, from the gglib `scripts/gglib_files.txt`
/// names), read by the agent decoder a hub's run is read with. gglib #1865
/// took the `image_render` wait ahead of them out of the file; the frame it
/// recorded until then is kept here, in `renderWaitUntil1865`.
final class ToolProgressWireTests: XCTestCase {
    private static let call = "call_1"

    /// The `image_render` wait gglib recorded ahead of a picture's frames
    /// until gglib #1865, which took it out of
    /// `contracts/runs/tool_progress.json`: the first frame of this fixture's
    /// copy before gglib 0.39.1's, byte for byte.
    private static let renderWaitUntil1865 = """
        {
            "position": 1,
            "reason": "image_render",
            "step": 12,
            "total": 20,
            "type": "waiting"
          }
        """

    private func events(_ line: String) -> [ChatEvent] {
        OpenAICompatibleProvider.agentEvents(SSEEvent(data: line))
    }

    /// The recorded frames, each as the events it means.
    private func recorded() throws -> [[ChatEvent]] {
        let object = try JSONSerialization.jsonObject(with: try Fixtures.data("gglib-tool-progress.json"))
        return try XCTUnwrap(object as? [Any]).map { frame in
            events(String(decoding: try JSONSerialization.data(withJSONObject: frame), as: UTF8.self))
        }
    }

    /// A reply that waits behind another picture, then draws one: the wait
    /// with its step and place, as gglib recorded it until #1865, then the
    /// recorded frames: the tool's line and its call, each stage of the
    /// picture with the counts it reported and no others, and the call's end
    /// and its answer ahead of the image it made.
    func testTheRecordedFramesOfAPictureReadAsItsWaitItsStagesAndItsEnd() throws {
        func stage(
            _ stage: ToolProgress.Stage, pass: Int? = nil, done: Int? = nil, total: Int? = nil, position: Int? = nil
        ) -> [ChatEvent] {
            [
                .toolProgress(
                    ToolProgress(
                        callID: Self.call, stage: stage, pass: pass, done: done, total: total, position: position))
            ]
        }
        let image = ImageRef(
            id: "8b6df8c11847ada8266bad5b8737f94c208c411a3ebe18e27aad31bfb7eb8767", mime: "image/png", width: 1024,
            height: 1024)
        XCTAssertEqual(
            [events(Self.renderWaitUntil1865)] + (try recorded()),
            [
                [.waiting(RunWait(reason: .imageRender, step: 12, total: 20, position: 1))],
                [.tool("Generate Image"), .toolCalled(DrawnHistoryWireTests.call)],
                stage(.queued, position: 1),
                stage(.loading),
                stage(.sampling, pass: 1, done: 1, total: 20),
                stage(.sampling, pass: 1, done: 20, total: 20),
                stage(.decoding),
                stage(.finishing),
                [
                    .toolEnded(Self.call),
                    .toolAnswered(
                        callID: Self.call, text: DrawnHistoryWireTests.drew, failed: false, duration: "76.0s"),
                    .images([image], callID: Self.call),
                ],
            ])
    }

    /// A wait for a model to load is its own reason, with the model and the
    /// time gglib sends with it, either of which a gglib from before them
    /// leaves out. A stage this build does not know, and a frame missing
    /// what it must have, mean nothing: the reply reads on. A wait's reason
    /// this build does not know is `.other`.
    func testAWaitForAModelAndFramesThatDoNotReadMeanNothing() {
        XCTAssertEqual(
            events(#"{"type":"waiting","reason":"model_load","step":0,"total":0,"position":0}"#),
            [.waiting(RunWait(reason: .modelLoad))])
        XCTAssertEqual(
            events(#"{"type":"waiting","reason":"model_load","step":0,"total":0,"position":0,"elapsed_ms":2500}"#),
            [.waiting(RunWait(reason: .modelLoad, elapsedMS: 2500))])
        XCTAssertEqual(
            events(#"{"type":"waiting","reason":"model_load","step":0,"total":0,"position":0,"model":"Qwen3-4B"}"#),
            [.waiting(RunWait(reason: .modelLoad, model: "Qwen3-4B"))])
        XCTAssertEqual(
            events(#"{"type":"waiting","reason":"disk","step":0,"total":0,"position":0}"#),
            [.waiting(RunWait(reason: .other))])
        XCTAssertEqual(events(#"{"type":"waiting","reason":"model_load"}"#), [])
        XCTAssertEqual(events(#"{"type":"tool_progress","tool_call_id":"c1","stage":"upscaling"}"#), [])
        XCTAssertEqual(events(#"{"type":"tool_progress","stage":"loading"}"#), [])
        XCTAssertEqual(
            events(#"{"type":"tool_call_complete","tool_name":"t","result":{"content":"x","success":true}}"#), [])
    }

    /// gglib 0.36.0's wait for a free agent slot, a reason this build does
    /// not know, reads as `.other` with its place, its time and its
    /// sentence, and a known reason reads as it did.
    func testAWaitForAReasonThisBuildDoesNotKnowKeepsItsSentence() {
        XCTAssertEqual(
            events(
                #"{"type":"waiting","reason":"agent_slot","step":0,"total":0,"position":2,"elapsed_ms":5000,"#
                    + #""said":"Waiting for a free agent slot, 2 in line\#u{2026} 5 s"}"#),
            [
                .waiting(
                    RunWait(
                        reason: .other, position: 2, elapsedMS: 5000,
                        said: "Waiting for a free agent slot, 2 in line\u{2026} 5 s"))
            ])
        XCTAssertEqual(
            events(#"{"type":"waiting","reason":"image_render","step":3,"total":20,"position":2}"#),
            [.waiting(RunWait(reason: .imageRender, step: 3, total: 20, position: 2))])
    }
}
