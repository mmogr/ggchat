import Foundation
import GGChatCore
import Synchronization

/// A run's events route answering with a recording of gglib's, byte for
/// byte, from the fixtures the core tests read. Each test uses its own host.
final class RecordedRun: URLProtocol, @unchecked Sendable {
    private static let bodies = Mutex<[String: Data]>([:])

    /// The recording `name` in `GGChatCoreTests/Fixtures`, beside this file's
    /// package.
    static func fixture(_ name: String) throws -> Data {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "GGChatCoreTests/Fixtures/\(name)")
        return try Data(contentsOf: file)
    }

    /// A provider whose every request at `host` is answered with `body`.
    static func provider(serving body: Data, at host: String) -> OpenAICompatibleProvider {
        bodies.withLock { $0[host] = body }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RecordedRun.self]
        return OpenAICompatibleProvider(
            baseURL: URL(string: "http://\(host)/v1")!, session: URLSession(configuration: configuration))
    }

    override static func canInit(with request: URLRequest) -> Bool { true }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host(), let body = Self.bodies.withLock({ $0[host] }) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
            return
        }
        let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/event-stream"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
