import Foundation

extension Converter {
    func correction(before caret: String, complete: Bool, source: Language,
                    manual: Bool = false, finished: Bool = false) -> Replacement? {
        if !manual, source == .ru, let change = YoFix.contextualChange(before: caret, complete: complete) {
            return change
        }
        var prefix = caret[...]
        var suffix = ""
        if manual || finished {
            while let last = prefix.last, " \t!?…".contains(last) {
                suffix.insert(prefix.removeLast(), at: suffix.startIndex)
            }
        }
        let word = String(prefix.reversed().prefix { !$0.isWhitespace && !"«»()!?“”".contains($0) }.reversed())
        guard !word.isEmpty, complete || word.count < prefix.count else { return nil }

        func attempt(_ token: String, tail: String) -> Replacement? {
            guard token.count <= 40 else { return nil }
            var change: Replacement
            if manual {
                let from: Language = token.contains(where: Self.isRussian) ? .ru :
                    token.contains(where: Self.isSpanishOnly) ? .es : .en
                var best: Replacement?
                var bestScore = 0
                var tied = false
                for target in Language.allCases where target != from {
                    guard let alt = Self.translate(token, from: from, to: target) else { continue }
                    let output = alt.lowercased()
                    let score = (Self.common(target).contains(output) ? 4 : 0) + (known(output, target) ? 2 : 0)
                    if score > bestScore {
                        bestScore = score
                        best = Replacement(original: token, text: alt, target: target)
                        tied = false
                    } else if score == bestScore && score > 0 {
                        tied = true
                    }
                }
                if let best, bestScore > 0, !tied {
                    change = best
                } else {
                    let fallback: Language = from == .en ? .ru : .en
                    guard let alt = Self.translate(token, from: from, to: fallback) else { return nil }
                    change = Replacement(original: token, text: alt, target: fallback)
                }
            } else {
                let normalized = StuckShift.fix(token)
                // A second capital must not hide a layout error (GHbdtn → Привет).
                if let auto = suggest(normalized ?? token, from: source, finished: finished) {
                    change = Replacement(original: token, text: auto.text, target: auto.target)
                } else if let fixed = normalized, !WordExceptions.contains(token),
                          EnabledLanguages.contains(source),
                          finished || known(fixed.lowercased(), source) {
                    change = Replacement(original: token, text: fixed, target: source)
                } else if finished, EnabledLanguages.contains(source), !TokenGuard.isProtected(token),
                          let fixed = SpellingFix.suggestion(for: token, language: source, known: known) {
                    change = Replacement(original: token, text: fixed, target: source)
                } else if finished, source == .ru, EnabledLanguages.contains(.ru), let fixed = YoFix.suggestion(for: token) {
                    change = Replacement(original: token, text: fixed, target: .ru)
                } else {
                    return nil
                }
                if finished {
                    var text = change.text
                    if change.target == .ru, let yo = YoFix.suggestion(for: text) { text = yo }
                    if let stuck = StuckShift.fix(text) { text = stuck }
                    change = Replacement(original: change.original, text: text, target: change.target)
                }
            }
            guard token.count >= 4 || finished || manual else { return nil }
            return Replacement(original: token + tail, text: change.text + tail, target: change.target)
        }
        // A final English period or comma may itself stand for ю or б.
        if !manual, let change = attempt(word, tail: suffix) { return change }
        var core = word
        while let last = core.last, ",.;:".contains(last) {
            suffix.insert(core.removeLast(), at: suffix.startIndex)
        }
        guard manual || word != core else { return nil }
        return attempt(core, tail: suffix)
    }
}

struct ControlTap {
    private var started: TimeInterval?
    private var held = false
    mutating func cancel() { started = nil }
    mutating func update(down: Bool, alone: Bool, time: TimeInterval) -> Bool {
        defer { held = down }
        if down && !held && alone {
            started = time
            return false
        }
        defer { cancel() }
        guard !down, held, alone, let started else { return false }
        return time >= started && time - started <= 0.55
    }
}

extension Replacement {
    func reversed(in current: String, previous: Language) -> Replacement? {
        guard current.hasPrefix(text) else { return nil }
        let rest = current.dropFirst(text.count)
        let letters = rest.prefix(while: \.isLetter)
        let trail = rest.dropFirst(letters.count)
        guard trail.allSatisfy({ " .,;:!?…".contains($0) }),
              letters.isEmpty || text.last?.isLetter == true else { return nil }
        let extra = Converter.translate(String(letters), from: target, to: previous)
        guard letters.isEmpty || extra != nil else { return nil }
        return Replacement(original: current, text: original + (extra ?? "") + trail, target: previous)
    }
}
