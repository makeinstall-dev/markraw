// SPDX-License-Identifier: GPL-3.0-or-later

import Combine
import Foundation
import Security
import Sparkle

/// App-wide wrapper around Sparkle's updater, so SwiftUI menus and settings can
/// observe it.
///
/// The updater only runs when ``Configuration/isEnabled``: a release build
/// whose `Info.plist` carries an https feed (`SUFeedURL`) and an EdDSA public
/// key (`SUPublicEDKey`, from the `SPARKLE_PUBLIC_ED_KEY` build setting), and
/// whose code signature names a team (a Developer ID; an ad hoc signature,
/// as `make install` makes without one, has none), so Sparkle never replaces
/// a copy someone built themselves with the official release.
/// Otherwise no Sparkle controller is created (no network, no "can't verify
/// updates" alert), `isEnabled` is false and the UI hides its update controls.
@MainActor
final class UpdateService: ObservableObject {
    /// Whether a build may update itself. Pure value so the rule is unit-testable.
    struct Configuration: Equatable {
        let feedURL: URL?
        let publicEDKey: String?
        let isDebugBuild: Bool
        let isSignedByTeam: Bool

        init(feedURL: String?, publicEDKey: String?, isDebugBuild: Bool, isSignedByTeam: Bool) {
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
            self.isSignedByTeam = isSignedByTeam
        }

        init(bundle: Bundle, isDebugBuild: Bool = Configuration.isDebugBuild) {
            self.init(feedURL: bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String,
                      publicEDKey: bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
                      isDebugBuild: isDebugBuild,
                      // Only read the signature when the rest would allow
                      // updates: debug builds and the test host skip it.
                      isSignedByTeam: !isDebugBuild && Configuration.teamIdentifier(of: bundle) != nil)
        }

        /// Debug builds (Xcode runs, the test host) and copies signed ad hoc
        /// never update themselves.
        var isEnabled: Bool { !isDebugBuild && isSignedByTeam && feedURL != nil && publicEDKey != nil }

        /// The team identifier in the bundle's code signature: set for a
        /// Developer ID (or any certificate from a developer account), nil for
        /// an ad hoc signature or an unsigned bundle. Reads the signature
        /// without validating it; Gatekeeper and Sparkle do the checking.
        static func teamIdentifier(of bundle: Bundle) -> String? {
            var code: SecStaticCode?
            guard SecStaticCodeCreateWithPath(bundle.bundleURL as CFURL, [], &code) == errSecSuccess,
                  let code else { return nil }
            var info: CFDictionary?
            guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
                  let info = info as? [String: Any],
                  let team = info[kSecCodeInfoTeamIdentifier as String] as? String,
                  !team.isEmpty else { return nil }
            return team
        }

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
