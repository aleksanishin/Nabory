import AppKit

enum TokenGuard {
    private static let tlds = [".com", ".org", ".net", ".io", ".dev", ".co", ".ru", ".es", ".gov", ".edu", ".app", ".ai"]

    static func isProtected(_ token: String) -> Bool {
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return true }
        if token.contains(where: { $0.unicodeScalars.contains { $0.properties.isEmoji && $0.value > 0x238C } }) { return true }
        if token.hasPrefix("#"), token.count > 1 { return true }
        if token.hasPrefix("@"), !token.contains(".") { return true }
        if looksLikeEmail(token) || looksLikeURL(token) || looksLikeFlag(token) || looksLikePath(token) || looksLikeVersion(token) || looksLikeDomain(token) {
            return true
        }
        let core = trimEdges(token)
        guard !core.isEmpty else { return true }
        let letters = core.contains(where: \.isLetter)
        let digits = core.contains(where: \.isNumber)
        if !letters { return true }
        // A period can be a Russian letter key, so only domains and versions stay protected.
        if digits { return true }
        if looksLikeIdentifier(core) || looksLikeAcronym(core) { return true }
        return false
    }

    static func isTechnical(_ token: String) -> Bool {
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return true }
        if isProtected(token) && !looksLikeAcronym(trimEdges(token)) { return true }
        return false
    }

    private static func trimEdges(_ token: String) -> String {
        var core = token[...]
        while let first = core.first, !first.isLetter && !first.isNumber { core.removeFirst() }
        while let last = core.last, !last.isLetter && !last.isNumber { core.removeLast() }
        return String(core)
    }

    private static func looksLikeEmail(_ token: String) -> Bool {
        guard let at = token.firstIndex(of: "@"), at != token.startIndex, token[token.index(after: at)...].contains(".") else { return false }
        return token.filter { $0 == "@" }.count == 1 && !token.hasSuffix("@")
    }

    private static func looksLikeURL(_ token: String) -> Bool {
        token.contains("://") || token.lowercased().hasPrefix("www.") || (token.contains("/") && hasTLD(token))
    }

    private static func looksLikeFlag(_ token: String) -> Bool {
        guard token.count >= 2, token.first == "-" else { return false }
        let second = token[token.index(after: token.startIndex)]
        return second.isLetter || second == "-"
    }

    private static func looksLikePath(_ token: String) -> Bool {
        if token.hasPrefix("~/") || token.hasPrefix("\\\\") { return true }
        if token.count >= 3 {
            let chars = Array(token)
            if chars[0].isLetter, chars[1] == ":", chars[2] == "/" || chars[2] == "\\" { return true }
        }
        guard let slash = token.firstIndex(where: { $0 == "/" || $0 == "\\" }) else { return false }
        return slash != token.startIndex && token.index(after: slash) != token.endIndex && !looksLikeURL(token)
    }

    private static func looksLikeVersion(_ token: String) -> Bool {
        let prefixed = token.first == "v" || token.first == "V"
        let body = prefixed ? token.dropFirst() : token[...]
        guard let first = body.first, first.isNumber else { return false }
        var dots = 0
        for char in body {
            if char.isNumber { continue }
            if char == "." { dots += 1; continue }
            return false
        }
        return dots >= 2 || (prefixed && dots >= 1)
    }

    private static func looksLikeDomain(_ token: String) -> Bool {
        guard token.contains("."), !token.hasPrefix("."), !token.hasSuffix("."), token.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }) else { return false }
        return hasTLD(token)
    }

    private static func hasTLD(_ token: String) -> Bool {
        let lower = token.lowercased()
        return tlds.contains { tld in
            guard let range = lower.range(of: tld), range.lowerBound != lower.startIndex else { return false }
            return range.upperBound == lower.endIndex || "/:?#".contains(lower[range.upperBound])
        }
    }

    private static func looksLikeIdentifier(_ token: String) -> Bool {
        if token.contains("_") { return true }
        if token.contains("-") {
            let parts = token.split(separator: "-", omittingEmptySubsequences: false)
            return parts.count >= 2 && token.contains(where: \.isUppercase)
        }
        var sawLower = false
        for char in token {
            if char.isUppercase && sawLower { return true }
            if char.isLowercase { sawLower = true }
        }
        return false
    }

    private static func looksLikeAcronym(_ token: String) -> Bool {
        (2...6).contains(token.count) && token.allSatisfy { $0.isUppercase && $0.isLetter }
    }
}

enum CorrectionPace: String, CaseIterable {
    case careful, normal, bold

    static var current: CorrectionPace {
        get { CorrectionPace(rawValue: UserDefaults.standard.string(forKey: "correctionPace") ?? "") ?? .careful }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "correctionPace") }
    }
}

enum EnabledLanguages {
    private static let key = "enabledLanguages"

    static var all: Set<Language> {
        get {
            let stored = UserDefaults.standard.stringArray(forKey: key)?.compactMap(Language.init(rawValue:)) ?? []
            let set = Set(stored)
            return set.isEmpty ? Set(Language.allCases) : set
        }
        set {
            let next = newValue.isEmpty ? Set(Language.allCases) : newValue
            UserDefaults.standard.set(next.map(\.rawValue).sorted(), forKey: key)
        }
    }

    static func contains(_ language: Language) -> Bool { all.contains(language) }

    @discardableResult
    static func set(_ language: Language, enabled: Bool) -> Bool {
        var next = all
        if enabled { next.insert(language) }
        else { next.remove(language) }
        guard !next.isEmpty else { return false }
        all = next
        return true
    }
}

enum CorrectionMemory {
    private static let key = "learnedCorrections"

    private static var pairs: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static func replacement(for token: String) -> Replacement? {
        let original = WordExceptions.normalize(token)
        guard let stored = pairs[original] else { return nil }
        let parts = stored.split(separator: "\t", maxSplits: 1).map(String.init)
        guard parts.count == 2, let target = Language(rawValue: parts[1]), EnabledLanguages.contains(target) else { return nil }
        return Replacement(original: token, text: parts[0], target: target)
    }

    static func accept(_ change: Replacement) {
        let original = WordExceptions.normalize(change.original)
        let text = change.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...40).contains(original.count), (2...40).contains(text.count),
              original.allSatisfy(\.isLetter), text.allSatisfy(\.isLetter),
              !TokenGuard.isTechnical(change.original.trimmingCharacters(in: .whitespacesAndNewlines)),
              !TokenGuard.isTechnical(text) else { return }
        var next = pairs
        next[original] = text + "\t" + change.target.rawValue
        if next.count > 500 {
            next.removeValue(forKey: next.keys.sorted().first ?? original)
        }
        pairs = next
    }

    static func forget(_ token: String) {
        var next = pairs
        next.removeValue(forKey: WordExceptions.normalize(token))
        pairs = next
    }

    static func reset() { pairs = [:] }
}

enum StuckShift {
    static func fix(_ token: String) -> String? {
        let chars = Array(token)
        guard chars.count >= 3, chars.allSatisfy(\.isLetter),
              chars[0].isLetter, chars[0].isUppercase,
              chars[1].isLetter, chars[1].isUppercase,
              chars.dropFirst(2).contains(where: { $0.isLetter && $0.isLowercase }),
              chars.dropFirst(2).allSatisfy({ !$0.isLetter || $0.isLowercase }) else { return nil }
        return String(chars[0]) + String(chars[1]).lowercased() + String(chars.dropFirst(2))
    }
}

enum YoFix {
    static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: "yoFix") }
        set { UserDefaults.standard.set(newValue, forKey: "yoFix") }
    }

    private static let words: [String: String] = [
        "еще": "ещё", "ее": "её", "мое": "моё", "твое": "твоё", "свое": "своё",
        "елка": "ёлка", "еж": "ёж", "мед": "мёд", "лед": "лёд",
        "самолет": "самолёт", "вертолет": "вертолёт", "ребенок": "ребёнок", "тетя": "тётя",
        "черный": "чёрный", "желтый": "жёлтый", "зеленый": "зелёный", "теплый": "тёплый",
        "легкий": "лёгкий", "тяжелый": "тяжёлый", "надежный": "надёжный",
        "прием": "приём", "объем": "объём", "подъем": "подъём",
        "счет": "счёт", "учет": "учёт", "расчет": "расчёт",
        "идет": "идёт", "дает": "даёт", "берет": "берёт", "несет": "несёт",
        "везет": "везёт", "живет": "живёт", "пьет": "пьёт", "поет": "поёт",
        "остается": "остаётся", "придется": "придётся", "найдет": "найдёт",
        "пойдет": "пойдёт", "придет": "придёт", "уйдет": "уйдёт", "войдет": "войдёт"
    ]

    // Match a small, bounded suffix. A bare "все" and plural subjects stay intact.
    static let contextLimit = 32
    private static let phrases: Set<String> = [
        "в порядке", "хорошо", "понятно", "равно", "ясно", "нормально",
        "будет хорошо", "будет в порядке", "получится", "готово", "так и есть"
    ]
    private static let leads: Set<String> = [
        "у меня", "у тебя", "у нас", "у вас", "у него", "у неё", "у них",
        "мне", "тебе", "нам", "вам", "ему", "ей", "им", "это", "тут", "здесь", "там"
    ]

    static func contextualChange(before caret: String, complete: Bool) -> Replacement? {
        let span = caret.suffix(contextLimit)
        guard span.count >= 8, span.contains(" ") else { return nil }
        var body = span
        while let last = body.last, " .,;:!?…»”".contains(last) { body.removeLast() }
        guard let match = body.range(of: "все ", options: [.backwards, .caseInsensitive]),
              phrases.contains(body[match.upperBound...].lowercased()) else { return nil }
        let left = body[..<match.lowerBound]
        let boundaries = ".!?…,:;—«“\n"
        if let prior = left.last, !prior.isWhitespace && !boundaries.contains(prior) { return nil }
        let lead = left.reversed().prefix { !boundaries.contains($0) }
        let context = String(lead.reversed()).trimmingCharacters(in: .whitespaces).lowercased()
        guard (lead.count < left.count || (complete && span.startIndex == caret.startIndex)),
              context.isEmpty || leads.contains(context),
              enabled, EnabledLanguages.contains(.ru) else { return nil }
        let original = String(span[match.lowerBound...])
        let exceptions = WordExceptions.words
        guard ["все", "Все", "ВСЕ"].contains(String(original.prefix(3))),
              !exceptions.contains("все"), !exceptions.contains(WordExceptions.normalize(original)) else { return nil }
        let fixed = original.prefix(2) + (original.hasPrefix("ВСЕ") ? "Ё" : "ё") + original.dropFirst(3)
        return Replacement(original: original, text: String(fixed), target: .ru, contextualYo: true)
    }

    static func suggestion(for token: String) -> String? {
        guard enabled, token.count >= 2, token.allSatisfy(\.isLetter),
              !WordExceptions.contains(token) else { return nil }
        let lower = token.lowercased()
        guard let fixed = words[lower], fixed != lower else { return nil }
        if token == token.uppercased() { return fixed.uppercased() }
        if token.first?.isUppercase == true { return fixed.prefix(1).uppercased() + fixed.dropFirst() }
        return fixed
    }
}

enum SpellingFix {
    static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: "spellingFix") }
        set { UserDefaults.standard.set(newValue, forKey: "spellingFix") }
    }

    private static let common: [Language: [String: String]] = [
        .en: ["recieve": "receive", "teh": "the", "becuase": "because", "seperate": "separate", "occured": "occurred", "adress": "address", "wich": "which", "thier": "their"],
        .ru: ["канешно": "конечно", "зделать": "сделать", "агенство": "агентство", "придти": "прийти", "извените": "извините"],
        .es: ["qeu": "que", "porqe": "porque", "tambien": "también", "xq": "porque"]
    ]

    static func suggestion(for token: String, language: Language, known: (String, Language) -> Bool) -> String? {
        guard enabled, token.count >= 3, token.allSatisfy(\.isLetter),
              !WordExceptions.contains(token) else { return nil }
        let lower = token.lowercased()
        if let fixed = common[language]?[lower] { return matchCase(token, fixed) }
        guard !known(lower, language) else { return nil }
        let checker = NSSpellChecker.shared
        let range = NSRange(location: 0, length: token.utf16.count)
        guard let guesses = checker.guesses(forWordRange: range, in: token, language: language.spelling, inSpellDocumentWithTag: 0),
              let best = guesses.first,
              best.lowercased() != lower,
              best.allSatisfy(\.isLetter),
              distance(lower, best.lowercased()) == 1,
              known(best.lowercased(), language) else { return nil }
        let close = guesses.prefix(2).filter { distance(lower, $0.lowercased()) == 1 }
        guard close.count == 1 else { return nil }
        return matchCase(token, best)
    }

    private static func matchCase(_ source: String, _ fixed: String) -> String {
        if source == source.uppercased() { return fixed.uppercased() }
        if source.first?.isUppercase == true { return fixed.prefix(1).uppercased() + fixed.dropFirst().lowercased() }
        return fixed.lowercased()
    }

    private static func distance(_ left: String, _ right: String) -> Int {
        let a = Array(left), b = Array(right)
        if abs(a.count - b.count) > 1 { return 2 }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i]
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current.append(min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost))
            }
            previous = current
        }
        return previous[b.count]
    }
}

enum Diagnostics {
    static var enabled: Bool {
        get { UserDefaults.standard.bool(forKey: "diagnosticLog") }
        set { UserDefaults.standard.set(newValue, forKey: "diagnosticLog") }
    }

    static var file: URL {
        let folder = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/Nabory", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("decisions.log")
    }

    static func note(_ kind: String, length: Int) {
        guard enabled else { return }
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(kind) len=\(length)\n"
        guard let data = line.data(using: .utf8) else { return }
        if FileManager.default.fileExists(atPath: file.path),
           let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: file)
        }
        if let size = try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int, size > 200_000 {
            try? FileManager.default.removeItem(at: file)
        }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: file)
    }
}

enum WordShape {
    static func strong(_ word: String, _ language: Language) -> Bool {
        let lower = word.lowercased()
        guard lower.count >= 5, lower.allSatisfy(\.isLetter) else { return false }
        let vowels: String
        let endings: [String]
        switch language {
        case .en:
            vowels = "aeiouy"
            endings = ["ing", "ed", "er", "ion", "ly"]
        case .es:
            vowels = "aeiouáéíóúü"
            endings = ["ción", "mente", "ado", "ido", "ar", "er", "ir"]
        case .ru:
            vowels = "аеёиоуыэюя"
            endings = ["ть", "ся", "ние", "ого", "ами", "ение"]
        }
        let vowelCount = lower.filter { vowels.contains($0) }.count
        return vowelCount >= 2 && endings.contains { lower.hasSuffix($0) }
    }

    static func hasVowel(_ word: String, _ language: Language) -> Bool {
        let vowels: String
        switch language {
        case .en: vowels = "aeiouy"
        case .es: vowels = "aeiouáéíóúü"
        case .ru: vowels = "аеёиоуыэюя"
        }
        return word.lowercased().contains { vowels.contains($0) }
    }
}
