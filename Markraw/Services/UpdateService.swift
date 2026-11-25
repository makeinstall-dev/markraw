// SPDX-License-Identifier: GPL-3.0-or-later

import Combine
import Foundation
import Sparkle

/// App-wide wrapper around Sparkle's updater, so SwiftUI menus and settings can
/// observe it.
///
/// The updater only runs when ``Configuration/isEnabled``: a release build
/// whose `Info.plist` carries an https feed (`SUFeedURL`) and an EdDSA public
/// key (`SUPublicEDKey`, from the `SPARKLE_PUBLIC_ED_KEY` build setting).
/// Otherwise no Sparkle controller is created — no network, no "can't verify
/// updates" alert — `isEnabled` is false and the UI hides its update controls.
@MainActor
final class UpdateService: ObservableObject {
    /// Whether a build may update itself. Pure value so the rule is unit-testable.
    struct Configuration: Equatable {
        let feedURL: URL?
        let publicEDKey: String?
        let isDebugBuild: Bool

        init(feedURL: String?, publicEDKey: String?, isDebugBuild: Bool) {
            let feed = feedURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let key = publicEDKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            // https only: Sparkle's trust model assumes a TLS-protected feed on
            // top of the EdDSA-signed archive.
            if let url = URL(string: feed), url.scheme == "https", url.host != nil {
                self.feedURL = url
            } else {
                self.feedURL = nil
            }
            self.publicEDKey = key.isEmpty ? nil : key
            self.isDebugBuild = isDebugBuild
        }

        init(bundle: Bundle, isDebugBuild: Bool = Configuration.isDebugBuild) {
            self.init(feedURL: bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String,
                      publicEDKey: bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
                      isDebugBuild: isDebugBuild)
        }

        /// Debug builds (Xcode runs, the test host) never update themselves.
        var isEnabled: Bool { !isDebugBuild && feedURL != nil && publicEDKey != nil }

        static var isDebugBuild: Bool {
            #if DEBUG
            return true
            #else
            return false
            #endif
        }
    }

    static let shared = UpdateService()

    private let controller: SPUStandardUpdaterController?
    private var cancellables = Set<AnyCancellable>()

    /// Whether "Check for Updates…" can run right now (false while a check or
    /// install is already in progress).
    @Published private(set) var canCheckForUpdates = false

    var isEnabled: Bool { controller != nil }

    var automaticallyChecksForUpdates: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set {
            objectWillChange.send()
            controller?.updater.automaticallyChecksForUpdates = newValue
        }
    }

    init(configuration: Configuration = Configuration(bundle: .main)) {
        guard configuration.isEnabled else {
            controller = nil
            return
        }
        let controller = SPUStandardUpdaterController(startingUpdater: true,
                                                      updaterDelegate: nil,
                                                      userDriverDelegate: nil)
        self.controller = controller
        // Combine (not a KVO closure) so the value lands on the main actor
        // without touching isolated state from a Sendable closure.
        controller.updater.publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.canCheckForUpdates = $0 }
            .store(in: &cancellables)
    }

    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }
}
