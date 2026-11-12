// SPDX-License-Identifier: GPL-3.0-or-later

import AppKit

/// Asks before a window closes by standing in as its `NSWindowDelegate`
/// (docs/decisions/0015).
/// `windowShouldClose(_:)` asks `shouldClose` first, then the original
/// delegate (SwiftUI's); every other delegate message goes to the original
/// delegate unchanged, through `responds(to:)` and `forwardingTarget(for:)`.
///
/// `NSWindow.close()` never asks the delegate, so programmatic closes (a
/// surplus restore window, the windows closing during quit) aren't affected;
/// the close button and File > Close (`performClose(_:)`) are.
final class WindowCloseGuard: NSObject, NSWindowDelegate {
    /// SwiftUI's delegate, held strongly while the guard is installed: AppKit
    /// caches what the guard responds to and sends it window notifications,
    /// so a released original would turn a forwarded message into an
    /// unrecognized selector. Handed back to the window at `windowWillClose`,
    /// which also breaks the window → guard → original cycle.
    private let original: NSWindowDelegate?
    private let shouldClose: @MainActor () -> Bool

    /// Associated-object key: the window keeps its guard alive.
    private static let key = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

    init(original: NSWindowDelegate?, shouldClose: @escaping @MainActor () -> Bool) {
        self.original = original
        self.shouldClose = shouldClose
    }

    /// Make the guard `window`'s delegate, wrapping the current one. Installing
    /// again replaces the earlier guard and keeps the same original delegate.
    @MainActor
    static func install(on window: NSWindow, shouldClose: @escaping @MainActor () -> Bool) {
        let current = window.delegate
        let original = (current as? WindowCloseGuard)?.original ?? current
        let closeGuard = WindowCloseGuard(original: original, shouldClose: shouldClose)
        objc_setAssociatedObject(window, key, closeGuard, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        window.delegate = closeGuard
    }

    /// The guard installed on `window`, if any (for tests).
    static func installed(on window: NSWindow) -> WindowCloseGuard? {
        objc_getAssociatedObject(window, key) as? WindowCloseGuard
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        let allowed = MainActor.assumeIsolated { shouldClose() }
        guard allowed else { return false }
        return original?.windowShouldClose?(sender) ?? true
    }

    /// Forward the close to the original, then step aside: the window gets
    /// its original delegate back and drops the guard.
    func windowWillClose(_ notification: Notification) {
        withExtendedLifetime(self) {
            original?.windowWillClose?(notification)
            guard let window = notification.object as? NSWindow else { return }
            if window.delegate === self { window.delegate = original }
            if Self.installed(on: window) === self {
                objc_setAssociatedObject(window, Self.key, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
        }
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let original, original.responds(to: aSelector) { return original }
        return super.forwardingTarget(for: aSelector)
    }
}
