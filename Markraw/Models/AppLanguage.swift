// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// The in-app language selection. By default the app follows the system
/// language (`.system`); the user can override it from Settings.
///
/// The override is implemented with the standard macOS `AppleLanguages`
/// `UserDefaults` key, which `Foundation` reads **at launch** to pick the
/// app's localization — so a change only takes full effect after relaunch.
/// We also persist the choice under our own ``Key/override`` key so we can
/// reliably tell whether the user picked a language (reading `AppleLanguages`
/// directly always returns the resolved system list, even with no override).
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case portugueseBrazil = "pt-BR"
    case portuguesePortugal = "pt-PT"
    case spanish = "es"
    case french = "fr"
    case italian = "it"
    case german = "de"
    case swedish = "sv"
    case norwegianBokmal = "nb"
    case polish = "pl"
    case russian = "ru"
    case ukrainian = "uk"
    case chineseSimplified = "zh-Hans"
    case chineseTraditional = "zh-Hant"
    case japanese = "ja"

    var id: String { rawValue }

    private enum Key {
        static let override = "appLanguageOverride"
        static let appleLanguages = "AppleLanguages"
    }

    /// The language (or language-region) tag to force — e.g. `"de"`, `"pt-BR"`
    /// — or `nil` for `.system`.
    var languageCode: String? {
        self == .system ? nil : rawValue
    }

    /// Name shown in the picker. The system option is localized; every actual
    /// language is shown as its own endonym so a user can recognize it
    /// regardless of the current UI language.
    var displayName: String {
        switch self {
        case .system: return String(localized: "System Default", comment: "Language picker option: follow the macOS system language")
        case .english: return "English"
        case .portugueseBrazil: return "Português (Brasil)"
        case .portuguesePortugal: return "Português (Portugal)"
        case .spanish: return "Español"
        case .french: return "Français"
        case .italian: return "Italiano"
        case .german: return "Deutsch"
        case .swedish: return "Svenska"
        case .norwegianBokmal: return "Norsk bokmål"
        case .polish: return "Polski"
        case .russian: return "Русский"
        case .ukrainian: return "Українська"
        case .chineseSimplified: return "简体中文"
        case .chineseTraditional: return "繁體中文"
        case .japanese: return "日本語"
        }
    }

    // MARK: - Persistence

    /// The currently selected language, read from our own override key.
    static func current(defaults: UserDefaults = LaunchMode.defaults) -> AppLanguage {
        guard let raw = defaults.string(forKey: Key.override),
              let language = AppLanguage(rawValue: raw) else { return .system }
        return language
    }

    /// Persist this selection and update `AppleLanguages` so the next launch
    /// uses it. `.system` clears the override so the app follows the system.
    func apply(defaults: UserDefaults = LaunchMode.defaults) {
        defaults.set(rawValue, forKey: Key.override)
        if let code = languageCode {
            defaults.set([code], forKey: Key.appleLanguages)
        } else {
            defaults.removeObject(forKey: Key.appleLanguages)
        }
    }
}
