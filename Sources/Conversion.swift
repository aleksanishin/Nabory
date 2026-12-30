import Foundation

enum Language: String, CaseIterable {
    case en, ru, es
    var next: Language {
        let all = Language.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
    var sourceIDs: [String] {
        switch self {
        case .en: return ["com.apple.keylayout.ABC"]
        case .ru: return ["com.apple.keylayout.Russian"]
        case .es: return ["com.apple.keylayout.Spanish-ISO", "com.apple.keylayout.Spanish", "com.apple.keylayout.LatinAmerican"]
        }
    }
    var spelling: String {
        switch self {
        case .en: return "en_US"
        case .ru: return "ru"
        case .es: return "es"
        }
    }
}

struct Replacement: Equatable {
    let original: String
    let text: String
    let target: Language
    var contextualYo = false
}

enum WordExceptions {
    private static let key = "wordExceptions"

    static var words: Set<String> {
        get {
            Set((UserDefaults.standard.stringArray(forKey: key) ?? []).map(normalize).filter { !$0.isEmpty })
        }
        set {
            UserDefaults.standard.set(Array(newValue).sorted(), forKey: key)
        }
    }

    static var list: [String] { words.sorted() }

    static func normalize(_ raw: String) -> String {
        var word = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while let last = word.last, " \t.,;:!?…".contains(last) { word.removeLast() }
        while let first = word.first, "«»\"“".contains(first) { word.removeFirst() }
        return word
    }

    static func contains(_ token: String) -> Bool {
        let word = normalize(token)
        guard !word.isEmpty else { return false }
        if words.contains(word) { return true }
        // Early conversion can fire on a prefix: keep typing the saved word intact.
        return words.contains { $0.hasPrefix(word) }
    }

    @discardableResult
    static func add(_ raw: String) -> Bool {
        let word = normalize(raw)
        guard (2...40).contains(word.count) else { return false }
        var set = words
        set.insert(word)
        words = set
        return true
    }

    static func remember(_ original: String) {
        add(original)
    }

    static func remove(_ raw: String) {
        var set = words
        set.remove(normalize(raw))
        words = set
    }
}

struct Converter {
    // Same physical keys on ABC, Russian, and Spanish. Punctuation keys can produce letters.
    private static let lower: [Language: [Character]] = [
        .en: Array("qwertyuiop[]asdfghjkl;'zxcvbnm,.\\"),
        .ru: Array("йцукенгшщзхъфывапролджэячсмитьбюё"),
        .es: Array("qwertyuiop`+asdfghjklñ´zxcvbnm,-ç")
    ]
    private static let upper: [Language: [Character]] = [
        .en: Array("QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>|"),
        .ru: Array("ЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮЁ"),
        .es: Array("QWERTYUIOP^*ASDFGHJKLÑ¨ZXCVBNM;:Ç")
    ]
    static let toEnglish = Dictionary(uniqueKeysWithValues: zip(lower[.ru]! + upper[.ru]!, lower[.en]! + upper[.en]!))

    static func translate(_ string: String, from source: Language, to target: Language) -> String? {
        guard source != target, let fromLower = lower[source], let fromUpper = upper[source],
              let toLower = lower[target], let toUpper = upper[target] else { return nil }
        var result = ""
        for char in string {
            if let index = fromLower.firstIndex(of: char) { result.append(toLower[index]); continue }
            if let index = fromUpper.firstIndex(of: char) { result.append(toUpper[index]); continue }
            return nil
        }
        return result.isEmpty ? nil : result
    }

    static func translate(_ string: String, from source: Language) -> String? {
        translate(string, from: source, to: source == .ru ? .en : .ru)
    }

    static func convertLetters(_ string: String, from source: Language, to target: Language) -> String? {
        guard source != target, let fromLower = lower[source], let fromUpper = upper[source],
              let toLower = lower[target], let toUpper = upper[target] else { return nil }
        var result = ""
        var changed = false
        for char in string {
            if let index = fromLower.firstIndex(of: char) {
                result.append(toLower[index])
                changed = true
            } else if let index = fromUpper.firstIndex(of: char) {
                result.append(toUpper[index])
                changed = true
            } else {
                result.append(char)
            }
        }
        return changed ? result : nil
    }

    func convertSelection(_ text: String, current: Language) -> Replacement? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, text.utf16.count <= 4000 else { return nil }
        let source: Language = text.contains(where: Self.isRussian) ? .ru :
            text.contains(where: Self.isSpanishOnly) ? .es :
            (current == .ru ? .en : current)
        let rivals = Language.allCases.filter { $0 != source && EnabledLanguages.contains($0) }
        var best: Replacement?
        var bestScore = 0
        for target in rivals {
            guard let converted = Self.convertLetters(text, from: source, to: target) else { continue }
            let score = converted.split { !$0.isLetter }.reduce(0) { total, part in
                let word = String(part).lowercased()
                return total + (known(word, target) || Self.common(target).contains(word) ? 2 : 0)
            }
            if score > bestScore {
                bestScore = score
                best = Replacement(original: text, text: converted, target: target)
            } else if best == nil {
                best = Replacement(original: text, text: converted, target: target)
            } else if score == bestScore, target == .en, source == .ru {
                best = Replacement(original: text, text: converted, target: target)
            }
        }
        if let best { return best }
        let fallback: Language = source == .ru ? .en : .ru
        guard EnabledLanguages.contains(fallback),
              let converted = Self.convertLetters(text, from: source, to: fallback) else { return nil }
        return Replacement(original: text, text: converted, target: fallback)
    }

    static func isRussian(_ char: Character) -> Bool {
        lower[.ru]!.contains(char) || upper[.ru]!.contains(char)
    }

    static func isSpanishOnly(_ char: Character) -> Bool {
        "ñÑçÇáéíóúüÁÉÍÓÚÜ¿¡".contains(char)
    }

    static func scriptMatches(_ word: String, _ language: Language) -> Bool {
        let letters = word.filter(\.isLetter)
        guard !letters.isEmpty else { return false }
        switch language {
        case .ru: return letters.allSatisfy(isRussian)
        case .en, .es: return letters.allSatisfy { !isRussian($0) }
        }
    }

    func known(_ word: String, _ language: Language) -> Bool {
        guard Self.scriptMatches(word, language) else { return false }
        if Self.common(language).contains(word) { return true }
        return dictionary(word, language)
    }

    static func common(_ language: Language) -> Set<String> {
        switch language {
        case .ru: return commonRussian
        case .en: return commonEnglish
        case .es: return commonSpanish
        }
    }

    static let starts: [Language: Set<String>] = [
        .ru: Set("прив здра спас добр пожа сего сейч поче пото кото проб пров пере напи сооб дого заяв уваж отве рабо може клав раск печа прог доку обра".split(separator: " ").map(String.init)),
        .en: Set("hell worl than plea morn engl mess test swit appl comp goog gith keyb writ proj meet".split(separator: " ").map(String.init)),
        .es: Set("hola grac maña señ uste amig abog".split(separator: " ").map(String.init))
    ]

    static let commonRussian: Set<String> = Set("""
    привет здравствуйте добрый доброе доброго день вечер утро утра вечера спасибо пожалуйста
    как что где зачем почему когда какой какая какие этом это так вот тут там есть было будет
    для или его она они мне нам вас вам мой моя мои ещё уже давай хочу надо мне все всё наш
    ваш мир нет кто чем сам под при про год раз два три дел дела могу пишу тест текст пока
    хорошо сегодня завтра сейчас можно нужно очень договор заявление суд работа вопрос
    """.split(whereSeparator: \.isWhitespace).map(String.init))
    static let commonEnglish: Set<String> = Set("""
    hello world good morning thanks thank please hey you the and are was how why for not now
    can yes all out new one day did has get but any see our who its his her too had she use
    from test text email mail mac apple swift google chrome openai chatgpt github telegram
    """.split(whereSeparator: \.isWhitespace).map(String.init))
    static let commonSpanish: Set<String> = Set("""
    hola gracias buenos buenos días bueno buena buenas como cómo estás usted señor señora
    porque cuando donde dónde para pero muy este esta esto también casa tiempo trabajo amigo
    amiga nombre mañana noche tarde siempre nunca ahora hoy bien mucho poco gente vida mundo
    país ciudad calle agua comida dinero familia hijo hija padre madre hermano hermana escuela
    libro papel pregunta respuesta abogado contrato documento reunión correo teclado computadora
    programa prueba texto idioma español años año
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    let dictionary: (String, Language) -> Bool

    func suggest(_ token: String, from source: Language, finished: Bool = false) -> Replacement? {
        guard (3...40).contains(token.count), EnabledLanguages.contains(source) else { return nil }
        if TokenGuard.isTechnical(token) { return nil }
        let input = token.lowercased()
        if WordExceptions.contains(input) { return nil }
        if let learned = CorrectionMemory.replacement(for: token), learned.target != source {
            return learned
        }
        let rivals = Language.allCases.filter { $0 != source && EnabledLanguages.contains($0) }
        let rivalCommon = rivals.contains { Self.common($0).contains(input) }
        if Self.common(source).contains(input) { return nil }
        if !rivalCommon && known(input, source) { return nil }

        var best: Replacement?
        var bestScore = 0
        var tied = false
        for target in rivals {
            guard let other = Self.translate(token, from: source, to: target),
                  other.allSatisfy(\.isLetter) else { continue }
            let output = other.lowercased()
            let common = Self.common(target).contains(output)
            let start = !finished && Self.starts[target]?.contains(output) == true
            let latinPair = source != .ru && target != .ru
            let exclusive = known(output, target) && Language.allCases
                .filter { $0 != target && ($0 == .ru) == (target == .ru) }
                .allSatisfy { !known(output, $0) }
            // English and Spanish share letters, so a dictionary-only switch waits until the word ends.
            let dictionaryHit = exclusive && (!latinPair || finished)
            guard other == other.lowercased() || other == other.uppercased()
                    || other.dropFirst().allSatisfy(\.isLowercase),
                  token.count > 3 || common,
                  finished || start || common || (!latinPair && token.count >= 6),
                  start || common || dictionaryHit else { continue }
            let score = (common ? 4 : 0) + (dictionaryHit ? 2 : 0) + (start ? 1 : 0)
            if score > bestScore {
                bestScore = score
                best = Replacement(original: token, text: other, target: target)
                tied = false
            } else if score == bestScore && score > 0 {
                // Same Latin text can be valid in English and Spanish. Keep the visible word and prefer English.
                if best?.text.lowercased() == other.lowercased() {
                    if target == .en { best = Replacement(original: token, text: other, target: target) }
                } else {
                    tied = true
                }
            }
        }
        if best == nil, !tied, source == .ru,
           let latin = Self.translate(token, from: .ru, to: .en),
           latin.allSatisfy(\.isLetter),
           latin == latin.lowercased() || latin == latin.uppercased() || latin.dropFirst().allSatisfy(\.isLowercase),
           finished || token.count >= 6,
           known(latin.lowercased(), .en) || known(latin.lowercased(), .es) {
            let preferSpanish = EnabledLanguages.contains(.es) && known(latin.lowercased(), .es) && !known(latin.lowercased(), .en)
            let target: Language = preferSpanish ? .es : .en
            if EnabledLanguages.contains(target) {
                let text = target == .en ? latin : (Self.translate(token, from: .ru, to: .es) ?? latin)
                best = Replacement(original: token, text: text, target: target)
            }
        }
        if best == nil, !tied, finished, CorrectionPace.current != .careful, !known(input, source) {
            best = shaped(token, from: source, rivals: rivals, bold: CorrectionPace.current == .bold)
        }
        return tied ? nil : best
    }

    private func shaped(_ token: String, from source: Language, rivals: [Language], bold: Bool) -> Replacement? {
        var found: Replacement?
        for target in rivals {
            guard let other = Self.translate(token, from: source, to: target), other.allSatisfy(\.isLetter) else { continue }
            let output = other.lowercased()
            let acceptable = known(output, target) || WordShape.strong(output, target) || (bold && output.count >= 5 && WordShape.hasVowel(output, target))
            guard acceptable else { continue }
            if let found, found.text.lowercased() != other.lowercased() { return nil }
            if found == nil || target == .en {
                found = Replacement(original: token, text: other, target: target)
            }
        }
        return found
    }
}
