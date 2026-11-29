import Foundation
import Synchronization

@testable import GGChatCore

/// gglib's runs routes, served in process per host. A run's events are the
/// data lines of a recorded chat stream, numbered from 1, then `event: run`
/// with the run's last report. Each test uses its own hosts.
final class RunHub: URLProtocol, @unchecked Sendable {
    struct Script: Sendable {
        /// The data of each event, in order; event `n` is `frames[n - 1]`.
        var frames: [String]
        /// The run's last report, sent as `event: run`.
        var ending: String
        /// The status and body a `PUT` is answered with.
        var put = (status: 201, body: "")
        /// Bytes of the next events body sent before the connection drops,
        /// once; nil sends it all.
        var cutAt: Int?
        /// Sends every event whatever `after` asked for.
        var ignoresAfter = false
        /// The status and body every events request is refused with.
        var refusal: (status: Int, body: String)?
        /// The `Content-Type` an events body is sent with.
        var eventsType = "text/event-stream"
        /// What is sent after the event numbered so, as written: a side
        /// event with a name and no `id:` line, or anything else.
        var beside: [Int: String] = [:]
        /// A whole events body as recorded, sent as it is in place of the
        /// frames, the report and anything beside them.
        var recorded: Data?
        /// The status and body a press of wrap-up is answered with; nil
        /// answers 200 with the run's info, `ending`, as gglib answers one.
        var wrapUp: (status: Int, body: String)?
    }

    private static let scripts = Mutex<[String: Script]>([:])
    private static let seen = Mutex<[String: [URLRequest]]>([:])

    static func serve(_ script: Script, at host: String) {
        scripts.withLock { $0[host] = script }
    }

    /// Drops the connection after `bytes` of the next events body.
    static func cut(at bytes: Int, at host: String) {
        scripts.withLock { $0[host]?.cutAt = bytes }
    }

    static func requests(at host: String) -> [URLRequest] {
        seen.withLock { $0[host] ?? [] }
    }

    static func provider(at host: String, log: any LogSink = NoopLogSink()) -> OpenAICompatibleProvider {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RunHub.self]
        return OpenAICompatibleProvider(
            baseURL: URL(string: "http://\(host)/v1")!, apiKey: "hub-key",
            session: URLSession(configuration: configuration),
            log: log)
    }

    /// The whole events body for a read after `after`.
    static func eventsBody(_ script: Script, after: Int) -> Data {
        if let recorded = script.recorded { return recorded }
        var text = ""
        for (index, frame) in script.frames.enumerated() where script.ignoresAfter || index + 1 > after {
            text += "id: \(index + 1)\ndata: \(frame)\n\n"
            text += script.beside[index + 1] ?? ""
        }
        text += "event: run\ndata: \(script.ending)\n\n"
        return Data(text.utf8)
    }

    /// A run's last report, as gglib writes it.
    static func report(
        _ id: String, _ status: String, lastSeq: Int, error: String? = nil, kind: String = "chat"
    ) -> String {
        let failure = error.map { #","error":{"code":"\#($0)","message":"it broke"}"# } ?? ""
        return #"{"id":"\#(id)","kind":"\#(kind)","status":"\#(status)","created_at_ms":1790000000000,"#
            + #""last_seq":\#(lastSeq)\#(failure)}"#
    }

    override static func canInit(with request: URLRequest) -> Bool { true }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host() else { return }
        Self.seen.withLock { $0[host] = ($0[host] ?? []) + [request] }
        guard var script = Self.scripts.withLock({ $0[host] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        let path = url.path()
        if request.httpMethod == "PUT" {
            respond(script.put.status, Data(script.put.body.utf8))
        } else if path.hasSuffix("/cancel") {
            respond(200, Data(script.ending.utf8))
        } else if path.hasSuffix("/wrap-up") {
            let answer = script.wrapUp ?? (200, script.ending)
            respond(answer.status, Data(answer.body.utf8), type: "application/json")
        } else if let refusal = script.refusal {
            respond(refusal.status, Data(refusal.body.utf8))
        } else {
            let after =
                URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first { $0.name == "after" }?.value.flatMap(Int.init) ?? 0
            var body = Self.eventsBody(script, after: after)
            if let cut = script.cutAt {
                body = body.prefix(cut)
                script.cutAt = nil
                Self.scripts.withLock { $0[host] = script }
            }
            respond(200, body, type: script.eventsType)
        }
    }

    private func respond(_ status: Int, _ body: Data, type: String = "text/event-stream") {
        guard let url = request.url else { return }
        let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
