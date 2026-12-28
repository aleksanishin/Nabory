import AppKit

var checks = 0
var errors = 0
func expect(_ result: Bool, _ title: String) {
    checks += 1
    if !result { print("FAIL:", title); errors += 1 }
}
let real = CommandLine.arguments.contains("--mac")
let savedExceptionsAtStart = WordExceptions.words
WordExceptions.words = []
let converter = Converter { word, lang in
    if !real { return false }
    return NSSpellChecker.shared.checkSpelling(of: word, startingAt: 0, language: lang.spelling,
                wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).length == 0
}
func check(_ input: String, _ output: String?, _ lang: Language = .en, end: Bool = false) {
    let result = converter.correction(before: input, complete: true, source: lang, finished: end)
    expect(result?.text == output, "\(input) → \(result?.text ?? "-") (expected \(output ?? "-"))")
}
check("ghbd","прив")
check("Ghbdtn","Привет")
check("GHBDTN","ПРИВЕТ")
check("рудд","hell",.ru)
check("Руддщ","Hello",.ru)
check("цщкдв","world",.ru)
check("ghbdtn ","привет ",end:true)
check("ghbdtn,","привет,",end:true)
check("rfr ","как ",end:true)
check("rfr",nil)
check("cgj",nil)
check("cgfcb,j","спасибо")
check("plhfdcndeqnt","здравствуйте")
check("ntcn","тест")
check("ljrE",nil)
check("email@ghbdtn",nil)
check("https://ghbdtn",nil)
check("v2.ghbdtn",nil)
check("ghbdtn1",nil)
check("привет",nil,.ru)
check("hello",nil)
check("ghbdtn","привет")
check("ghbdtn!","привет!",end:true)
check("abc ghbdtn","привет")
check("today",nil)
check("руддщ ","hello ",.ru,end:true)
if real {
    check("ghtrhfcyj","прекрасно")
    check("сщьзгеук","computer",.ru)
    check("rjycnbnewbz","конституция")
    check("interne", nil)
    let computadora = converter.correction(before:"computadora", complete:true, source:.en, finished:true)
    expect(computadora?.text == "computadora" && computadora?.target == .es, "computadora on ABC")
    let document = converter.correction(before:"document", complete:true, source:.es, finished:true)
    expect(document?.text == "document" && document?.target == .en, "document on Spanish")
    for word in ["документ","судебный","приветствие","заключение","спасибо","работа","квартира","тестирование","компьютер","требование","заседание","программа","законодательство","hello","meeting","testing","beautiful","computer","document","internet","keyboard","yesterday","please","thanks","language","application","lawyer","example"] {
        let lang: Language = Converter.toEnglish[word.first!] != nil ? .ru : .en
        let wrong = Converter.translate(word, from:lang)!
        var converted = false
        for n in 4...word.count {
            let prefix = String(word.prefix(n))
            let mapped = String(wrong.prefix(n))
            check(prefix, nil, lang)
            let result = converter.correction(before: mapped, complete:true, source:lang == .ru ? .en : .ru)
            if let result, !converted { expect(result.text == prefix, "prefix \(word)"); converted = true }
        }
        expect(converted,"early detection \(word)")
    }
}
expect(Converter.translate("ёЁхХъЪжЖэЭбБюЮ", from:.ru) == "\\|[{]};:'\",<.>", "Mac punctuation")
expect(Converter.translate("привет", from:.ru, to:.es) == "ghbdtn", "ru to es letters")
expect(Converter.translate("рщдф", from:.ru, to:.es) == "hola", "hola keys")
expect(Converter.translate("año", from:.es, to:.en) == "a;o", "spanish enye key")
expect(Converter.translate("фжщ", from:.ru, to:.es) == "año", "enye from Russian keys")
check("ghbdtn", "привет", .es)
check("hello", nil, .en)
check("hola", nil, .es)
check("рщдф", "hola", .ru)
let helloFromSpanish = converter.correction(before:"hello", complete:true, source:.es, finished:true)
expect(helloFromSpanish?.text == "hello" && helloFromSpanish?.target == .en, "hello on Spanish layout")
let holaFromEnglish = converter.correction(before:"hola", complete:true, source:.en, finished:true)
expect(holaFromEnglish?.text == "hola" && holaFromEnglish?.target == .es, "hola on ABC")
expect(converter.correction(before:"ghbdtn", complete:true, source:.en, manual:true)?.text == "привет", "manual still Russian")
expect(converter.correction(before:"рщдф", complete:true, source:.ru, manual:true)?.text == "hola", "manual Spanish")
for (k,v) in Converter.toEnglish {
    expect(Converter.translate(String(k), from:.ru, to:.en) == String(v), "roundtrip \(k)")
}
expect(converter.correction(before:"ghbdtn",complete:false,source:.en) == nil,"partial word")
expect(converter.correction(before:"abc ",complete:true,source:.ru,manual:true)?.text == "фис ","explicit")
let change = Replacement(original:"Ghbd",text:"Прив",target:.ru)
expect(change.reversed(in:"Привет! ",previous:.en)?.text == "Ghbdtn! ","undo completion")
expect(change.reversed(in:"Привет люди",previous:.en) == nil,"next word")
expect(change.reversed(in:"Друг",previous:.en) == nil,"moved")
var control = ControlTap()
expect(!control.update(down:true,alone:true,time:1),"down")
expect(control.update(down:false,alone:true,time:1.2),"tap")
_ = control.update(down:true,alone:true,time:2)
control.cancel()
expect(!control.update(down:false,alone:true,time:2.1),"Ctrl+C")
_ = control.update(down:true,alone:true,time:3)
expect(!control.update(down:false,alone:true,time:4),"held")
expect(Hotkey.layoutDefault.display == "Control", "default layout key")
expect(Hotkey.replaceDefault.display == "Double Shift", "default replace key")
expect(Hotkey.parse(Hotkey.replaceDefault.stored) == Hotkey.replaceDefault, "replace key roundtrip")
expect(Hotkey.reserved(Hotkey(keyCode: 49, control: true)), "control-space reserved")
expect(!Hotkey.reserved(Hotkey.replaceDefault), "replace shortcut allowed")
expect(Hotkey.parse(Hotkey.legacyReplace.stored) == Hotkey.legacyReplace, "legacy replace roundtrip")
var doubleShift = DoubleShift()
expect(!doubleShift.update(down: true, alone: true, both: false, time: 1), "first shift down")
expect(!doubleShift.update(down: false, alone: true, both: false, time: 1.1), "first shift tap")
expect(!doubleShift.update(down: true, alone: true, both: false, time: 1.25), "second shift down")
expect(doubleShift.update(down: false, alone: true, both: false, time: 1.35), "double shift")
_ = doubleShift.update(down: true, alone: true, both: false, time: 2)
doubleShift.cancel()
expect(!doubleShift.update(down: false, alone: true, both: false, time: 2.1), "shift with a letter")
expect(converter.convertSelection("ghbdtn rfr ltkf", current: .en)?.text == "привет как дела", "select latin to russian")
expect(converter.convertSelection("руддщ цщкдв", current: .ru)?.text == "hello world", "select russian to english")
expect(StuckShift.fix("ПРивет") == "Привет", "stuck shift russian")
expect(StuckShift.fix("HEllo") == "Hello", "stuck shift english")
expect(StuckShift.fix("ПРИВЕТ") == nil, "all caps stay")
let savedYo = YoFix.enabled
YoFix.enabled = true
expect(converter.correction(before: "еще ", complete: true, source: .ru, finished: true)?.text == "ещё ", "yo еще")
expect(converter.correction(before: "все ", complete: true, source: .ru, finished: true) == nil, "все stays")
YoFix.enabled = false
expect(converter.correction(before: "еще ", complete: true, source: .ru, finished: true) == nil, "yo off")
YoFix.enabled = savedYo
expect(converter.correction(before: "ПРивет ", complete: true, source: .ru, finished: true)?.text == "Привет ", "fix stuck shift")
let savedLayoutKey = Hotkeys.layout
let savedUndoKey = Hotkeys.undo
let savedReplaceKey = Hotkeys.replace
Hotkeys.reset()
expect(!Hotkeys.conflict(Hotkey(tap: .control), ignoring: "layout"), "shared control tap allowed")
expect(Hotkeys.conflict(Hotkey.replaceDefault, ignoring: "layout"), "layout cannot take double shift")
expect(Hotkeys.conflict(Hotkey(keyCode: 49, control: true), ignoring: "replace"), "reserved shortcut rejected")
Hotkeys.layout = savedLayoutKey
Hotkeys.undo = savedUndoKey
Hotkeys.replace = savedReplaceKey
expect(WordExceptions.normalize("  Ghbdtn, ") == "ghbdtn", "normalize exception")
expect(WordExceptions.add("Ghbdtn!"), "add exception")
expect(WordExceptions.contains("ghbdtn"), "exception stored")
expect(WordExceptions.contains("ghbd"), "prefix of exception")
check("ghbd", nil)
check("ghbdtn", nil)
expect(converter.correction(before:"ghbdtn ", complete:true, source:.en, finished:true) == nil, "finished exception")
expect(converter.correction(before:"ghbdtn", complete:true, source:.en, manual:true)?.text == "привет", "manual ignores exception")
WordExceptions.remove("GHBDTN")
check("ghbd", "прив")
check("ghbdtn", "привет")
expect(!WordExceptions.add(" "), "empty exception")
WordExceptions.words = savedExceptionsAtStart
let savedPace = CorrectionPace.current
let savedLanguages = EnabledLanguages.all
let savedSpelling = SpellingFix.enabled
CorrectionPace.current = .careful
EnabledLanguages.all = Set(Language.allCases)
SpellingFix.enabled = false
CorrectionMemory.reset()
expect(TokenGuard.isProtected("iPhone"), "camelCase protected")
expect(TokenGuard.isProtected("NASA"), "acronym protected")
expect(TokenGuard.isProtected("СВК"), "russian acronym protected")
expect(!TokenGuard.isTechnical("GHBDTN"), "caps word can still convert")
expect(TokenGuard.isProtected("user_name"), "snake protected")
expect(TokenGuard.isProtected("https://example.com"), "url protected")
expect(!TokenGuard.isProtected("ghbdtn"), "plain word open")
expect(!TokenGuard.isTechnical("pfrk.xtybt"), "russian period key stays convertible")
expect(TokenGuard.isProtected("example.com"), "domain protected")
check("лунашч", nil, .ru, end: true)
CorrectionPace.current = .bold
check("лунашч", "keyfix", .ru, end: true)
CorrectionPace.current = .careful
EnabledLanguages.set(.es, enabled: false)
let holaOff = converter.correction(before: "hola", complete: true, source: .en, finished: true)
expect(holaOff == nil, "spanish off")
EnabledLanguages.all = savedLanguages.isEmpty ? Set(Language.allCases) : savedLanguages
SpellingFix.enabled = true
check("recieve", "receive", end: true)
check("recieve", nil)
check("СВК", nil, .ru, end: true)
WordExceptions.add("канешно")
check("канешно", nil, .ru, end: true)
WordExceptions.remove("канешно")
SpellingFix.enabled = false
CorrectionMemory.accept(Replacement(original: "лунашч", text: "keyfix", target: .en))
check("лунашч", "keyfix", .ru, end: true)
CorrectionMemory.reset()
CorrectionPace.current = savedPace
EnabledLanguages.all = savedLanguages.isEmpty ? Set(Language.allCases) : savedLanguages
SpellingFix.enabled = savedSpelling
let savedAllowed = Exclusions.allowedIDs
Exclusions.allowedIDs = []
for id in ["com.apple.Terminal","com.apple.dt.Xcode","com.todesktop.230313mzl4w4u92","com.microsoft.VSCode","com.googlecode.iterm2","com.apple.Passwords","com.google.antigravity"] {
    expect(Exclusions.blocked(id), id)
}
expect(!Exclusions.blocked("com.apple.TextEdit"),"TextEdit")
Exclusions.toggleAllowed("com.todesktop.230313mzl4w4u92")
expect(!Exclusions.blocked("com.todesktop.230313mzl4w4u92"),"allow Grok Build")
expect(Exclusions.blocked("com.apple.dt.Xcode"),"Xcode stays blocked")
Exclusions.toggleAllowed("com.apple.Passwords")
expect(Exclusions.blocked("com.apple.Passwords"),"passwords stay blocked")
Exclusions.allowedIDs = savedAllowed
func finish() -> Never {
    WordExceptions.words = savedExceptionsAtStart
    print("\(checks) checks, \(errors) failures")
    exit(errors == 0 ? 0 : 1)
}
if !real { finish() }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:400,height:160),styleMask:[.titled],backing:.buffered,defer:false)
let text = NSTextView(frame:NSRect(x:0,y:0,width:400,height:90))
let password = NSSecureTextField(frame:NSRect(x:0,y:100,width:300,height:32))
window.contentView!.addSubview(text)
window.contentView!.addSubview(password)
text.string="my ghbdtn"
window.makeFirstResponder(text)
text.setSelectedRange(NSRange(location:9,length:0))
let root = AXUIElementCreateApplication(getpid())
var edited = false, protected = false
func walk(_ obj:AXUIElement){
    let editor = Editor(element:obj)
    if editor.read("AXSubrole") as? String == "AXSecureTextField" { protected = !editor.safe }
    if editor.read("AXRole") as? String == "AXTextArea" {
        expect(editor.safe,"ordinary text")
        let change = Replacement(original:"ghbdtn", text:"привет",target:.ru)
        expect(!editor.replace(change,at:8),"stale caret")
        expect(editor.replace(change,at:9),"AX replace")
        expect(text.string == "my привет" && text.selectedRange().location == 9,"AX result")
        text.setSelectedRange(NSRange(location:3,length:6))
        expect(editor.replaceSelection("привет", with: "ghbdtn"), "AX selection replace")
        expect(text.string == "my ghbdtn" && text.selectedRange().length == 6, "AX selection result")
        edited = true
    }
    for e in editor.read("AXChildren") as? [AXUIElement] ?? [] { walk(e) }
}
window.orderBack(nil)
DispatchQueue.main.asyncAfter(deadline:.now()+0.2) {
    walk(root)
    expect(edited && protected,"native editor + secure field")
    finish()
}
app.run()
