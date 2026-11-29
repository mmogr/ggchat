import GGChatCore
import SwiftUI

/// "Wrap up thinking", gglib's words for its window's button, after the time
/// of a stretch of thinking that runs. A press ends that step's thinking and
/// the reply goes on (`AppModel+WrapUp`); nothing on screen says a press was
/// made. One line of the caption font, as the row it sits on, so the row is
/// no taller with it. It is pressed over more than that line: its touch area
/// is `touchHeight` high around its middle, a content shape that takes up no
/// room, so the rows around it do not move.
struct WrapUpButton: View {
    /// How high the area a press lands in is: the least a touch target
    /// should be.
    static let touchHeight: CGFloat = 44
    let press: @MainActor () -> Void

    var body: some View {
        Button(action: press) {
            Text(GGLibWords.wrapUpThinking)
                .contentShape(.interaction, TouchArea(height: Self.touchHeight))
        }
        .buttonStyle(.plain)
        .font(.caption)
        .foregroundStyle(.tint)
        .lineLimit(1)
        .fixedSize()
        .accessibilityIdentifier("live-wrap-up")
    }
}

/// The area a press of `WrapUpButton` lands in: as wide as the button, and
/// `height` high around its middle, or the button's own height where that is
/// more.
nonisolated struct TouchArea: Shape {
    let height: CGFloat

    func path(in rect: CGRect) -> Path {
        let high = max(height, rect.height)
        return Path(CGRect(x: rect.minX, y: rect.midY - high / 2, width: rect.width, height: high))
    }
}
