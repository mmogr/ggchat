import XCTest

@testable import GGChatCore

/// A press of "Wrap up thinking" on the wire, against `RunHub`: gglib's
/// `POST /v1/gglib/runs/{id}/wrap-up`, the sibling of cancel, with no body
/// and under the provider's key, the same route for a run of a chat kept
/// on this phone and for a turn on one of the Mac's chats (gglib's
/// `docs/remote.md` at ce7c3da7, the two paragraphs on wrap-up). It is
/// answered with the run's info whether or not gglib sent the press on,
/// and refused as any run route is.
final class WrapUpWireTests: XCTestCase {
    private let id = "run-wrap-7d1e"

    private func serve(at host: String, answer: (status: Int, body: String)? = nil) {
        var script = RunHub.Script(frames: [], ending: RunHub.report(id, "in_progress", lastSeq: 2))
        script.wrapUp = answer
        RunHub.serve(script, at: host)
    }

    /// Each request the hub at `host` was sent, as its method and path.
    private func sent(at host: String) -> [String] {
        RunHub.requests(at: host).map { "\($0.httpMethod ?? "-") \($0.url?.path() ?? "-")" }
    }

    /// The hub at `host` was sent one press and nothing else: a POST to the
    /// run's own wrap-up route, with no body and no type for one, under the
    /// key.
    private func assertOnePress(at host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(sent(at: host), ["POST /v1/gglib/runs/\(id)/wrap-up"], file: file, line: line)
        let press = try XCTUnwrap(RunHub.requests(at: host).first, file: file, line: line)
        XCTAssertNil(press.httpBody, file: file, line: line)
        XCTAssertNil(press.bodyStreamData, file: file, line: line)
        XCTAssertNil(press.value(forHTTPHeaderField: "Content-Type"), file: file, line: line)
        XCTAssertEqual(press.value(forHTTPHeaderField: "Authorization"), "Bearer hub-key", file: file, line: line)
    }

    /// A press on a run posts to its wrap-up route with no body, sends no
    /// cancel, and reads the run's info it is answered with.
    func testAPressOnARunPostsToItsWrapUpRouteWithNoBodyAndSendsNoCancel() async throws {
        let host = "wrap-up.runs.test"
        serve(at: host)
        let info = try await RunHub.provider(at: host).wrapUpRun(id: id)
        let report = RunInfo(id: id, kind: .chat, status: .inProgress, createdAtMs: 1_790_000_000_000, lastSeq: 2)
        XCTAssertEqual(info, report)
        try assertOnePress(at: host)
    }

    /// A press on a turn of one of the Mac's chats is the same route.
    func testAPressOnATurnOfAMacsChatIsTheSameRoute() async throws {
        let host = "wrap-up-turn.runs.test"
        serve(at: host)
        _ = try await RunHub.provider(at: host).wrapUpTurn(runID: id)
        try assertOnePress(at: host)
    }

    /// Stop still posts to the run's cancel route, on both kinds of chat,
    /// and never to its wrap-up route.
    func testStopStillPostsToCancelAndNeverToWrapUp() async throws {
        let host = "wrap-up-stop.runs.test"
        serve(at: host)
        let provider = RunHub.provider(at: host)
        _ = try await provider.cancelRun(id: id)
        _ = try await provider.cancelTurn(runID: id)
        XCTAssertEqual(sent(at: host), ["POST /v1/gglib/runs/\(id)/cancel", "POST /v1/gglib/runs/\(id)/cancel"])
    }

    /// A refused press is the run route's error, its code and all, and a
    /// hub that cannot be reached is a transport error.
    func testARefusedOrUnreachablePressIsTheRunRoutesError() async throws {
        let refusals = [(404, RunCode.notFound), (409, "cannot_wrap_up")]
        for (index, (status, code)) in refusals.enumerated() {
            let host = "wrap-up-refused-\(index).runs.test"
            serve(at: host, answer: (status, #"{"error":{"code":"\#(code)","message":"refused"}}"#))
            do {
                let info = try await RunHub.provider(at: host).wrapUpRun(id: id)
                XCTFail("a \(status) was taken as \(info)")
            } catch {
                XCTAssertEqual(error, .server(status: status, code: code, message: "refused"))
            }
        }
        do {
            let info = try await RunHub.provider(at: "nobody.wrap-up.runs.test").wrapUpRun(id: id)
            XCTFail("a hub nobody serves answered \(info)")
        } catch {
            guard case .transport = error else { return XCTFail("an unreachable hub was \(error)") }
        }
    }

    /// A press's run id reaches the hub and no log line, as on every run
    /// route.
    func testAPressesRunIDNeverReachesALogLine() async throws {
        let host = "wrap-up-quiet.runs.test"
        serve(at: host)
        let log = CapturingLogSink()
        _ = try await RunHub.provider(at: host, log: log).wrapUpRun(id: id)
        XCTAssertEqual(RunHub.requests(at: host).count, 1)
        XCTAssertFalse(log.lines.isEmpty, "the provider does log, so an empty log would prove nothing")
        for line in log.lines {
            XCTAssertFalse(line.contains(id), "a run's id in a log line: \(line)")
        }
    }

    /// The app never calls llama-server's own control route, which gglib's
    /// endpoint serves for a press made some other way
    /// (`contracts/proxy/control.json` there): no source file names it.
    /// And the press is offered by the run's info alone, so no source file
    /// reads a feature word for it, and no feature this build reads is one.
    func testNoSourceNamesTheControlRouteOrAFeatureWordForThePress() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Sources")
        let files =
            FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
        XCTAssertGreaterThan(files.count, 100, "the scan read too few files to prove anything")
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            XCTAssertFalse(text.contains("completions/control"), file.lastPathComponent)
            XCTAssertFalse(text.contains(#""wrap_up""#), file.lastPathComponent)
        }
        XCTAssertFalse(GGLibFeature.allCases.contains { $0.rawValue == "wrap_up" })
    }
}
