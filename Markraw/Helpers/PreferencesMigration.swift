// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// One-time move of the user's preferences into the bundle-id domain.
///
/// Up to 1.9.1 the app's Info.plist had no `CFBundleIdentifier`, so
/// `UserDefaults.standard` was the process-name domain **`Markraw`**
/// (~/Library/Preferences/Markraw.plist): favorites, every setting,
/// `AppleLanguages`, window frames. With the identifier set, `.standard` is
/// `com.carlosroberto.markraw`. On the first launch, copy every key of the old
/// domain over — generically, no hand-kept list — then set a flag so it never
/// runs again. The old domain is left in place, so an older build still finds
/// its preferences (rollback).
///
/// Conflicts: the old domain wins for every key it has. It's what every
/// shipped build has been reading and writing; anything already in the
/// bundle-id domain could only come from some older build that briefly had an
/// identifier (on the maintainer's machine that file is an empty dict).
/// Keys only in the new domain are kept.
enum PreferencesMigration {
    static let legacyDomain = "Markraw"
    static let doneKey = "migratedLegacyPreferencesDomain"

    /// Copy `legacy`'s keys into `target` unless already done. Returns the
    /// keys copied (empty when already done or nothing to copy).
    @discardableResult
    static func migrate(legacy: [String: Any]?, into target: UserDefaults) -> [String] {
        guard !target.bool(forKey: doneKey) else { return [] }
        let entries = (legacy ?? [:]).filter { $0.key != doneKey }
        for (key, value) in entries {
            target.set(value, forKey: key)
        }
        target.set(true, forKey: doneKey)
        return entries.keys.sorted()
    }

    /// Migrate from the persistent domain named `legacyDomain` into `target`.
    @discardableResult
    static func migrate(legacyDomain: String, into target: UserDefaults) -> [String] {
        migrate(legacy: target.persistentDomain(forName: legacyDomain), into: target)
    }

    /// At launch, before anything reads preferences. Skipped when the bundle
    /// has no identifier (`.standard` would *be* the legacy domain), in the
    /// unit-test host, which must not touch the user's real domains, and in a
    /// UI test (`MARKRAW_UI_TEST`), whose preferences are a throwaway suite.
    /// The parameters are seams for tests (which must never use the real
    /// domains); the app calls it with the defaults.
    static func runAtLaunch(bundle: Bundle = .main,
                            environment: [String: String] = ProcessInfo.processInfo.environment,
                            legacyDomain: String = legacyDomain,
                            into target: UserDefaults = .standard) {
        guard environment["XCTestConfigurationFilePath"] == nil,
              !LaunchMode.isUITest(environment: environment),
              let id = bundle.bundleIdentifier, id != Self.legacyDomain else { return }
        migrate(legacyDomain: legacyDomain, into: target)
    }
}
