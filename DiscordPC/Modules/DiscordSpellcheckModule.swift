import Foundation
import UIKit

@MainActor
final class DiscordSpellcheckModule {
    static let shared = DiscordSpellcheckModule()

    private static let learnedWordsKey = "v7.spellcheck.learnedWords"

    private let textChecker = UITextChecker()
    private var learnedWords: Set<String> = []

    private init() {
        let saved = UserDefaults.standard.stringArray(forKey: Self.learnedWordsKey) ?? []
        var initialSet = Set<String>()
        for word in saved {
            let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            initialSet.insert(trimmed.lowercased())
            if !UITextChecker.hasLearnedWord(trimmed) {
                UITextChecker.learnWord(trimmed)
            }
        }
        learnedWords = initialSet
    }

    func registerModule() {
        let languages = availableLanguages()
        let count = languages.count
        let detail = count > 0
            ? "UITextChecker activo (\(count) diccionarios del sistema)"
            : "UITextChecker inicializado"

        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_spellcheck",
                displayName: "Discord Spellcheck",
                windowsBinary: "discord_spellcheck.node",
                iosFramework: "UIKit (UITextChecker)",
                version: DesktopIdentityScripts.discordDesktopVersion,
                status: .active,
                detail: detail
            )
        )
    }

    func isMisspelled(_ word: String, language: String? = nil) -> Bool {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if learnedWords.contains(trimmed.lowercased()) || UITextChecker.hasLearnedWord(trimmed) {
            return false
        }

        let resolvedLanguage = resolveLanguage(language)
        let nsWord = trimmed as NSString
        let range = NSRange(location: 0, length: nsWord.length)
        let misspelledRange = textChecker.rangeOfMisspelledWord(
            in: trimmed,
            range: range,
            startingAt: 0,
            wrap: false,
            language: resolvedLanguage
        )
        return misspelledRange.location != NSNotFound
    }

    func suggestions(for word: String, language: String? = nil) -> [String] {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let resolvedLanguage = resolveLanguage(language)
        let nsWord = trimmed as NSString
        let range = NSRange(location: 0, length: nsWord.length)
        return textChecker.guesses(forWordRange: range, in: trimmed, language: resolvedLanguage) ?? []
    }

    func learnWord(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        UITextChecker.learnWord(trimmed)
        let normalized = trimmed.lowercased()
        let inserted = learnedWords.insert(normalized).inserted
        var persistedList = UserDefaults.standard.stringArray(forKey: Self.learnedWordsKey) ?? []
        if inserted || !persistedList.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            persistedList.append(trimmed)
            UserDefaults.standard.set(persistedList, forKey: Self.learnedWordsKey)
        }
    }

    func availableLanguages() -> [String] {
        UITextChecker.availableLanguages
    }

    private func resolveLanguage(_ requested: String?) -> String {
        let available = UITextChecker.availableLanguages
        guard !available.isEmpty else {
            return requested?.replacingOccurrences(of: "-", with: "_") ?? "en_US"
        }

        if let requested, !requested.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let normalized = requested
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "-", with: "_")
            if let exact = available.first(where: { $0.caseInsensitiveCompare(normalized) == .orderedSame }) {
                return exact
            }
            if let prefix = normalized.split(separator: "_").first {
                let prefixStr = String(prefix)
                if let match = available.first(where: {
                    $0.caseInsensitiveCompare(prefixStr) == .orderedSame
                        || $0.lowercased().hasPrefix(prefixStr.lowercased() + "_")
                }) {
                    return match
                }
            }
        }

        for preferred in Locale.preferredLanguages {
            let normalized = preferred.replacingOccurrences(of: "-", with: "_")
            if let exact = available.first(where: { $0.caseInsensitiveCompare(normalized) == .orderedSame }) {
                return exact
            }
            if let prefix = normalized.split(separator: "_").first {
                let prefixStr = String(prefix)
                if let match = available.first(where: {
                    $0.caseInsensitiveCompare(prefixStr) == .orderedSame
                        || $0.lowercased().hasPrefix(prefixStr.lowercased() + "_")
                }) {
                    return match
                }
            }
        }

        if let english = available.first(where: { $0.hasPrefix("en") }) {
            return english
        }
        return available[0]
    }
}
