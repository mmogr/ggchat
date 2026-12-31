#if canImport(AppKit)
    import GGChatCore
    import SwiftUI
    import XCTest

    @testable import GGChatUI

    /// How the row over the message field shares its width, read from the
    /// row laid out: the status pill and the ring keep their own width and
    /// the model name gives way; the status pill is cut, on one line, only
    /// once the name is as short as it goes; stacked, its words wrap inside
    /// the row; and a pill that is not there leaves no gap.
    @MainActor
    final class PillRowTests: XCTestCase {
        /// The sizes the parts of a row came to.
        private final class Seen {
            var model = CGSize.zero
            var status = CGSize.zero
            var ring = CGSize.zero
            var row = CGSize.zero
        }

        /// A row to lay out: which pills it holds, and how.
        private struct Case {
            var status: SessionStatus? = .pipe(.idle)
            var name = PillRowTests.longName
            var ring = true
            var typeSize = DynamicTypeSize.large
            var listTakesTheRow = false
            /// Whether the row is given the width it would take with all
            /// the room it wanted, and not the width it is laid out in.
            var ownWidth = false
        }

        /// Longer than any row here has room for.
        nonisolated private static let longName = "Qwen4 35B A3B Instruct Q4_K_M GGUF Unsloth Dynamic 2.0"
        private static let reading = ContextReading(
            promptTokens: 6_400, completionTokens: 100, contextSize: 32_768, model: "m")!
        /// The widest things the pill says: a pipe's, and the engine's.
        private static let wordiest: [SessionStatus] = [
            .pipe(.idle), .pipe(.closed), .engine(.notLoaded), .engine(.loading(fraction: 1)), .engine(.failed),
        ]
        private static let spacing = PillRow<EmptyView, EmptyView, EmptyView>.spacing

        /// The status pill's label, as the composer builds it.
        private func label(of status: SessionStatus) -> some View {
            PillLabel(words: status.words, symbol: status.symbol, wrapsWhenStacked: true).monospacedDigit()
        }

        /// The size the status pill's label comes to with `width` and no
        /// neighbours.
        private func alone(_ status: SessionStatus, width: CGFloat) -> CGSize {
            let seen = Seen()
            HostedLayout.layOut(
                label(of: status).onGeometryChange(for: CGSize.self, of: \.size) { seen.status = $0 }, width: width)
            return seen.status
        }

        private func laidOut(_ row: Case, width: CGFloat) -> Seen {
            let seen = Seen()
            let pills = PillRow(listTakesTheRow: row.listTakesTheRow) {
                PillLabel(words: row.name, symbol: "cpu")
                    .onGeometryChange(for: CGSize.self, of: \.size) { seen.model = $0 }
            } status: {
                if let status = row.status {
                    label(of: status).onGeometryChange(for: CGSize.self, of: \.size) { seen.status = $0 }
                }
            } ring: {
                if row.ring {
                    ContextRing(reading: Self.reading)
                        .onGeometryChange(for: CGSize.self, of: \.size) { seen.ring = $0 }
                }
            }
            HostedLayout.layOut(
                pills
                    .fixedSize(horizontal: row.ownWidth, vertical: false)
                    .onGeometryChange(for: CGSize.self, of: \.size) { seen.row = $0 }
                    .environment(\.dynamicTypeSize, row.typeSize),
                width: width)
            return seen
        }

        /// What every width below is worked out from: the sizes of the three
        /// with all the room they want, the least the model pill can be, and
        /// the narrowest row the status pill has its whole width in.
        private struct Measures {
            let own: Seen
            let leastModel: CGFloat
            let fits: CGFloat
        }

        private func measures(of status: SessionStatus) throws -> Measures {
            let own = laidOut(Case(status: status), width: 4_000)
            let least = laidOut(Case(status: status), width: 1).model.width
            // A host that reports nothing fails here, and is not read as a
            // row with nothing in it.
            for size in [own.model, own.status, own.ring] {
                _ = try XCTUnwrap(size.width > 0 && size.height > 0 ? size : nil, "the hosted row reported no sizes")
            }
            XCTAssertLessThan(least, own.model.width, "the model name cannot be cut short")
            // The three, the model pill at its least, and the room between.
            let fits = (least + own.status.width + own.ring.width + 3 * Self.spacing).rounded(.up) + 1
            return Measures(own: own, leastModel: least, fits: fits)
        }

        /// From the narrowest row the status pill fits in whole, and wider:
        /// the pill is its own size, on one line, the row is inside its
        /// width, and the model name is the one cut short.
        func testTheModelNameGivesWayAndTheStatusPillKeepsItsWidth() throws {
            for status in Self.wordiest {
                let measured = try measures(of: status)
                let (own, fits) = (measured.own, measured.fits)
                for width in stride(from: fits, through: fits + 120, by: 20) {
                    let seen = laidOut(Case(status: status), width: width)
                    let what = "\(status.words) in a row \(width) wide"
                    XCTAssertEqual(seen.status, own.status, "the status pill gave way: \(what)")
                    XCTAssertLessThanOrEqual(seen.row.width, width + 0.5, "the row ran past its width: \(what)")
                    XCTAssertLessThan(seen.model.width, own.model.width, "the model name was not cut: \(what)")
                    XCTAssertEqual(seen.model.height, own.model.height, "the model name wrapped: \(what)")
                    XCTAssertEqual(seen.ring, own.ring, "the ring gave way: \(what)")
                }
            }
        }

        /// With room to spare each of the three is its own size: giving way
        /// first does not mean getting less than it needs when there is
        /// enough, with the spacer beside it taking the rest.
        func testWithRoomToSpareEveryPillHasItsOwnWidth() throws {
            let own = try measures(of: .pipe(.idle)).own
            let roomy = own.model.width + own.status.width + own.ring.width + 3 * Self.spacing + 200
            let seen = laidOut(Case(), width: roomy)
            XCTAssertEqual(seen.model, own.model)
            XCTAssertEqual(seen.status, own.status)
            XCTAssertEqual(seen.ring, own.ring)
            XCTAssertEqual(seen.row.width, roomy, accuracy: 0.5, "the row does not fill its width")
        }

        /// Narrower than that, the status pill is cut short on its one line
        /// and never broken over two, and the row stays inside its width.
        /// It is cut no more than it has to be: it is the size it comes to
        /// alone with all the row holds but the ring and the least of the
        /// model pill, so the model pill kept nothing the status pill needed.
        func testTooNarrowARowCutsTheStatusPillOnItsOneLine() throws {
            for status in Self.wordiest {
                let measured = try measures(of: status)
                let (own, leastModel) = (measured.own, measured.leastModel)
                let width = measured.fits - 30
                let seen = laidOut(Case(status: status), width: width)
                let what = "\(status.words) in a row \(width) wide"
                XCTAssertEqual(seen.status.height, own.status.height, "the status pill is not one line: \(what)")
                XCTAssertLessThan(seen.status.width, own.status.width, "the status pill was not cut: \(what)")
                let left = width - own.ring.width - 3 * Self.spacing - leastModel
                XCTAssertEqual(
                    seen.status, alone(status, width: left), "the model pill kept room the status pill needed: \(what)")
                XCTAssertLessThanOrEqual(seen.row.width, width + 0.5, "the row ran past its width: \(what)")
            }
        }

        /// At an accessibility type size the three are stacked. The status
        /// pill's words wrap inside the row, and the model pill, whose list
        /// is sized for one line of it, stays on one and is cut short.
        func testStackedTheStatusPillWrapsInsideTheRowAndTheModelPillStaysOnOneLine() throws {
            let loading = SessionStatus.engine(.loading(fraction: 1))
            let own = try measures(of: loading).own
            let width = own.status.width - 12
            let seen = laidOut(Case(status: loading, typeSize: .accessibility1), width: width)
            XCTAssertGreaterThan(seen.status.height, own.status.height, "the status pill did not wrap")
            XCTAssertLessThanOrEqual(seen.status.width, width + 0.5, "the status pill ran past the row")
            XCTAssertEqual(seen.model.height, own.model.height, "the model pill is not one line")
            XCTAssertLessThanOrEqual(seen.model.width, width + 0.5, "the model pill ran past the row")
            XCTAssertLessThanOrEqual(seen.row.width, width + 0.5, "the row ran past its width")
            let stackedHeight = seen.model.height + seen.status.height + seen.ring.height + 2 * Self.spacing
            XCTAssertEqual(seen.row.height, stackedHeight, accuracy: 0.5, "the three are not stacked")
            // Side by side at the same width the same words are one line.
            XCTAssertEqual(laidOut(Case(status: loading), width: width).status.height, own.status.height)
        }

        /// A pill that is not there takes no room and leaves no gap, side by
        /// side or stacked; and the open list, where it takes the row, has
        /// it without the status pill.
        func testAPillThatIsNotThereLeavesNoGap() throws {
            let own = try measures(of: .pipe(.idle)).own
            let (model, status) = (own.model, own.status)
            let (ring, gap) = (own.ring, Self.spacing)
            // Side by side, the row's own width: its pills, the spacer at
            // nothing, and one gap between each two of those.
            let beside: [(Case, CGFloat)] = [
                (Case(ownWidth: true), model.width + status.width + ring.width + 3 * gap),
                (Case(status: nil, ownWidth: true), model.width + ring.width + 2 * gap),
                (Case(ring: false, ownWidth: true), model.width + status.width + 2 * gap),
                (Case(status: nil, ring: false, ownWidth: true), model.width + gap),
                (Case(listTakesTheRow: true, ownWidth: true), model.width + ring.width + 2 * gap),
            ]
            for (row, width) in beside {
                let what = "status \(row.status != nil), ring \(row.ring), list \(row.listTakesTheRow)"
                XCTAssertEqual(laidOut(row, width: 4_000).row.width, width, accuracy: 0.5, what)
            }
            // Stacked, the row's height: its pills and one gap between each.
            let stacked: [(Case, CGFloat)] = [
                (Case(typeSize: .accessibility1), model.height + status.height + ring.height + 2 * gap),
                (Case(status: nil, typeSize: .accessibility1), model.height + ring.height + gap),
                (Case(ring: false, typeSize: .accessibility1), model.height + status.height + gap),
                (Case(status: nil, ring: false, typeSize: .accessibility1), model.height),
                // Stacked, the list takes no row from the status pill.
                (
                    Case(typeSize: .accessibility1, listTakesTheRow: true),
                    model.height + status.height + ring.height + 2 * gap
                ),
            ]
            for (row, height) in stacked {
                let what = "stacked: status \(row.status != nil), ring \(row.ring), list \(row.listTakesTheRow)"
                XCTAssertEqual(laidOut(row, width: 4_000).row.height, height, accuracy: 0.5, what)
            }
        }
    }
#endif
