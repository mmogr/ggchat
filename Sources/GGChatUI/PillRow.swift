import SwiftUI

extension EnvironmentValues {
    /// Whether the pills are stacked, one above the next, and not side by
    /// side. `PillRow` sets it and `PillLabel` reads it, so the type size
    /// they stack at is decided in one place.
    @Entry fileprivate var pillsAreStacked = false
}

/// The row over the message field: the model pill, the status pill and the
/// context ring, and which of them gives way when they do not all fit.
///
/// Side by side, the status pill and the ring keep their own width and the
/// model pill has what is left, so a long model name is cut short before
/// anything else is. The status pill's words are cut only once the model
/// pill is as narrow as it goes, and are never broken over two lines. Two
/// pills with an equal say halved the row between them, and "Connecting"
/// wrapped beside a model name that still had room to give. The row is
/// aligned on its bottom edge, so the ring and the status pill stay where
/// they are while the model pill grows upward into its list. With
/// `listTakesTheRow` the open list has that row without the status pill.
///
/// At an accessibility type size the three are stacked, each with the
/// row's whole width, and the status pill's words wrap inside it.
///
/// A pill that is not there takes no room and leaves no gap: the stacks
/// space the views they are given, and an absent one is no view.
struct PillRow<ModelPill: View, StatusPill: View, Ring: View>: View {
    /// The room between two of the three, side by side or stacked.
    static var spacing: CGFloat { 8 }

    @Environment(\.dynamicTypeSize) private var typeSize
    /// Whether the model pill, open as its list, has the side-by-side row
    /// without the status pill.
    var listTakesTheRow = false
    @ViewBuilder let model: ModelPill
    @ViewBuilder let status: StatusPill
    @ViewBuilder let ring: Ring

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        Group {
            if stacked {
                VStack(alignment: .leading, spacing: Self.spacing) {
                    model
                    status
                    ring
                }
            } else {
                HStack(alignment: .bottom, spacing: Self.spacing) {
                    // The one that gives way. The spacer takes only what
                    // the three leave, whatever their say.
                    model.layoutPriority(-1)
                    if !listTakesTheRow { status }
                    Spacer(minLength: 0)
                    ring
                }
            }
        }
        .environment(\.pillsAreStacked, stacked)
    }
}

/// A pill's symbol and its words, in a pill's font and padding. The glass
/// round it, and what a press does, are the composer's.
///
/// One line while the pills are side by side, which is what lets `PillRow`
/// cut a pill short and not break it in two. Stacked, a pill that
/// `wrapsWhenStacked` takes the lines its words need.
struct PillLabel: View {
    @Environment(\.pillsAreStacked) private var stacked
    let words: String
    let symbol: String
    /// Whether the words wrap while the pills are stacked. The status pill's
    /// do: they are the whole of what it says. The model pill's do not: its
    /// list, open above it, is sized for a pill one line high.
    var wrapsWhenStacked = false

    var body: some View {
        Label(words, systemImage: symbol)
            .labelStyle(.titleAndIcon)
            .font(.callout)
            .lineLimit(stacked && wrapsWhenStacked ? nil : 1)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
    }
}
