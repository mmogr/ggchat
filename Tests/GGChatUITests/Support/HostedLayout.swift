#if canImport(AppKit)
    import AppKit
    import SwiftUI

    /// A view laid out off screen at a width, so a test can read the sizes
    /// its parts came to. The sizes are read with `onGeometryChange` on the
    /// parts, by the test that builds the view.
    ///
    /// On a Mac only: `swift test` runs there, and a Mac draws text smaller
    /// than an iPhone and does not scale it with the type size. So a test
    /// reads the widths it needs from the views themselves and never names
    /// one in points.
    @MainActor
    enum HostedLayout {
        /// Lays `view` out `width` wide. `onGeometryChange` reports after
        /// the pass that placed the views, so the run loop is turned once
        /// and the views are laid out again before this returns.
        static func layOut(_ view: some View, width: CGFloat) {
            let host = NSHostingView(rootView: view.frame(width: width, alignment: .leading))
            host.frame = CGRect(x: 0, y: 0, width: width, height: 800)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.layoutSubtreeIfNeeded()
        }
    }
#endif
