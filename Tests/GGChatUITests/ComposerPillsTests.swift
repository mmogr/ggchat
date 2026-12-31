#if canImport(AppKit)
    import GGChatCore
    import SwiftUI
    import XCTest

    @testable import GGChatUI

    /// The composer itself, laid out with a pipe that is still connecting, a
    /// long model name and a context ring: the row its pills are in is one
    /// pill high. `PillRowTests` holds how the row shares its width; this
    /// holds that the composer's pills are in that row and are its labels.
    @MainActor
    final class ComposerPillsTests: XCTestCase {
        private static let ticket = "pipeadlvvgabqkyqvn6vjp7nhslea45a5yls6pnkmizfv4bbu2hxa5iruaaauhlp2na"
        private static let longName = "Qwen4 35B A3B Instruct Q4_K_M GGUF Unsloth Dynamic 2.0"

        /// The size a view comes to, laid out `width` wide.
        private func size(of view: some View, width: CGFloat) -> CGSize {
            var seen = CGSize.zero
            HostedLayout.layOut(view.onGeometryChange(for: CGSize.self, of: \.size) { seen = $0 }, width: width)
            return seen
        }

        /// "Connecting" beside a model name with room still to give was
        /// broken over two lines once the ring was on the row too, and the
        /// composer stood a line taller for it. It is as tall in a row that
        /// only just holds the three as in one with room to spare.
        func testTheComposerIsNoTallerWhileItsPipeConnects() async throws {
            let registry = LoopbackProviderRegistry()
            let gate = GatedConnector(registry: registry)
            let defaults = UserDefaults(suiteName: "ComposerPillsTests.\(UUID().uuidString)")!
            let model = AppModel(
                store: InMemoryStore(), secrets: InMemorySecrets(), log: NoopLogSink(), registry: registry,
                pipeConnector: gate, diagnostics: Diagnostics(defaults: defaults),
                now: { Date(timeIntervalSince1970: 1_700_000_000) })
            let config = ProviderConfig(
                name: "home", kind: .pipe(ticketDigest: Ticket.digest(Self.ticket)), defaultModel: Self.longName)
            try model.addProvider(config, credentials: [.ticket: Self.ticket, .token: "secret-token"])
            var conversation = model.newConversation(with: config)
            conversation.context = ContextReading(
                promptTokens: 6_400, completionTokens: 100, contextSize: 32_768, model: Self.longName)

            // A dial held at the gate, so the pill goes on saying Connecting.
            let dial = Task { await model.connectPipe(for: config) }
            for _ in 0..<200 where model.pipeStatus(for: config.id) != .idle { await Task.yield() }
            let status = try XCTUnwrap(model.sessionStatus(for: conversation))
            XCTAssertEqual(status, .pipe(.idle))
            XCTAssertEqual(status.words, "Connecting")
            XCTAssertEqual(model.shownModelName(for: conversation), Self.longName)
            let reading = try XCTUnwrap(model.contextReading(for: conversation), "no ring is on the row")

            // The row's parts, each alone, and so the narrowest row that
            // holds the status pill whole. The composer pads the row, by no
            // more than `padding` a side.
            let pill = size(of: PillLabel(words: status.words, symbol: status.symbol).fixedSize(), width: 2_000)
            let ring = size(of: ContextRing(reading: reading), width: 2_000)
            let leastModel = size(of: PillLabel(words: Self.longName, symbol: "cpu"), width: 1)
            for part in [pill, ring, leastModel] {
                _ = try XCTUnwrap(part.width > 0 && part.height > 0 ? part : nil, "the hosted views reported no sizes")
            }
            let padding: CGFloat = 20
            let fits = leastModel.width + pill.width + ring.width + 3 * PillRow<EmptyView, EmptyView, EmptyView>.spacing
            let composer = Composer(conversation: conversation, pickingModel: .constant(false)).environment(model)
            let roomy = size(of: composer, width: 760)
            XCTAssertGreaterThan(roomy.height, pill.height, "the hosted composer reported no size")
            XCTAssertEqual(model.sessionStatus(for: conversation), .pipe(.idle), "the dial landed under the test")
            for width in stride(from: fits + 2 * padding, through: fits + 2 * padding + 40, by: 10) {
                let tight = size(of: composer, width: width)
                XCTAssertEqual(tight.height, roomy.height, "the composer is taller in a row \(width) wide")
                XCTAssertLessThanOrEqual(tight.width, width + 0.5, "the composer ran past its width at \(width)")
            }
            XCTAssertEqual(model.sessionStatus(for: conversation), .pipe(.idle), "the dial landed under the test")

            gate.open()
            await dial.value
            await model.open(config).value
        }
    }
#endif
