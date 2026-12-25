import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private let engine = Engine()
    private let menu = NSMenu()
    private var item: NSStatusItem!
    private var window: NSWindow!
    private var timer: Timer?
    private let status = NSTextField(labelWithString: "")
    private let hint = NSTextField(wrappingLabelWithString: "")
    private let action = NSButton()
    private let example = NSTextField()
    private let modes = NSSegmentedControl(labels: ["Automatic", "Manual only"],
                                          trackingMode: .selectOne, target: nil, action: nil)
    private let descriptionLabel = NSTextField(wrappingLabelWithString: "")
    private let login = NSButton(checkboxWithTitle: "Launch at login", target: nil, action: nil)
    private let sound = NSButton(checkboxWithTitle: "Sound when the layout changes", target: nil, action: nil)
    private let layoutsTitle = NSTextField(labelWithString: "")
    private let englishLayout = NSButton(checkboxWithTitle: "English", target: nil, action: nil)
    private let russianLayout = NSButton(checkboxWithTitle: "Russian", target: nil, action: nil)
    private let spanishLayout = NSButton(checkboxWithTitle: "Spanish", target: nil, action: nil)
    private let paceTitle = NSTextField(labelWithString: "")
    private let pace = NSSegmentedControl(labels: ["Careful", "Normal", "Bold"], trackingMode: .selectOne, target: nil, action: nil)
    private let spelling = NSButton(checkboxWithTitle: "Fix ordinary typos", target: nil, action: nil)
    private let diagnostics = NSButton(checkboxWithTitle: "Write a local decision log", target: nil, action: nil)
    private let exportWords = NSButton(title: "Export", target: nil, action: nil)
    private let importWords = NSButton(title: "Import", target: nil, action: nil)
    private let exceptionsTitle = NSTextField(labelWithString: "Exception words")
    private let exceptionsHint = NSTextField(wrappingLabelWithString: "An undone word is remembered. You can also add your own.")
    private let exceptionsScroll = NSScrollView()
    private let exceptionsTable = NSTableView()
    private let exceptionField = NSTextField()
    private let addException = NSButton(title: "Add", target: nil, action: nil)
    private let removeException = NSButton(title: "Remove", target: nil, action: nil)
    private let foot = NSTextField(wrappingLabelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "Nabory")
    private var paused = false
    private var conflict: Bool {
        NSWorkspace.shared.runningApplications.contains { app in
            ["ru.yandex.desktop.PuntoSwitcher", "tech.caramba.switcher"].contains(app.bundleIdentifier ?? "")
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.menu = menu
        menu.delegate = self
        menu.autoenablesItems = false
        buildWindow()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(focusChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        refresh()
        if !engine.active || !UserDefaults.standard.bool(forKey: "introduced") || conflict {
            show()
            UserDefaults.standard.set(true, forKey: "introduced")
        }
    }

    @objc private func focusChanged() { engine.reset() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }

    private func refresh() {
        let trusted = AXIsProcessTrusted()
        if paused || !trusted {
            if engine.active { engine.stop() }
        } else if !engine.active {
            engine.start()
        }
        let ready = engine.active
        item.button?.title = paused ? "АⅡЯ" : ready ? (engine.manual ? "А·Я" : "А⇄Я") : "АЯ!"
        item.button?.toolTip = L.s("brand")
        window.title = L.s("brand")
        titleLabel.stringValue = L.s("brand")
        status.stringValue = paused ? L.s("statusPaused") : ready ? L.s("statusWorking") :
            trusted ? L.s("statusRestart") : L.s("statusAccess")
        status.textColor = ready ? .systemGreen : .labelColor
        hint.stringValue = paused ? L.s("hintPaused") :
            !trusted ? L.s("hintAccess") :
            !ready ? L.s("hintRestart") :
            conflict ? L.s("hintConflict") :
            L.s("hintReady")
        action.title = paused ? L.s("actionResume") : trusted ? L.s("actionCheck") : L.s("actionAccess")
        action.isHidden = ready
        modes.setLabel(L.s("modeAuto"), forSegment: 0)
        modes.setLabel(L.s("modeManual"), forSegment: 1)
        modes.selectedSegment = engine.manual ? 1 : 0
        descriptionLabel.stringValue = engine.manual ? L.s("descManual") : L.s("descAuto")
        example.placeholderString = engine.manual ? L.s("exampleManual") : L.s("exampleAuto")
        login.title = L.s("login")
        sound.title = L.s("sound")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        sound.state = Sound.enabled ? .on : .off
        layoutsTitle.stringValue = L.s("layoutsTitle")
        englishLayout.title = L.s("langEnglish")
        russianLayout.title = L.s("langRussian")
        spanishLayout.title = L.s("langSpanish")
        englishLayout.state = EnabledLanguages.contains(.en) ? .on : .off
        russianLayout.state = EnabledLanguages.contains(.ru) ? .on : .off
        spanishLayout.state = EnabledLanguages.contains(.es) ? .on : .off
        paceTitle.stringValue = L.s("paceTitle")
        pace.setLabel(L.s("paceCareful"), forSegment: 0)
        pace.setLabel(L.s("paceNormal"), forSegment: 1)
        pace.setLabel(L.s("paceBold"), forSegment: 2)
        pace.selectedSegment = CorrectionPace.allCases.firstIndex(of: CorrectionPace.current) ?? 0
        spelling.title = L.s("spelling")
        spelling.state = SpellingFix.enabled ? .on : .off
        diagnostics.title = L.s("diagnostics")
        diagnostics.state = Diagnostics.enabled ? .on : .off
        exportWords.title = L.s("exportWords")
        importWords.title = L.s("importWords")
        exceptionsTitle.stringValue = L.s("exceptionsTitle")
        exceptionsHint.stringValue = L.s("exceptionsHint")
        exceptionField.placeholderString = L.s("exceptionPlaceholder")
        addException.title = L.s("add")
        removeException.title = L.s("remove")
        foot.stringValue = L.s("footer")
        exceptionsTable.reloadData()
        removeException.isEnabled = exceptionsTable.selectedRow >= 0
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        menu.removeAllItems()
        func add(_ title: String, _ selector: Selector?, checked: Bool = false) {
            let entry = menu.addItem(withTitle: title, action: selector, keyEquivalent: "")
            entry.isEnabled = selector != nil
            entry.target = self
            entry.state = checked ? .on : .off
        }
        add(L.s("brand") + "  ·  " + (paused ? L.s("menuPaused") : engine.active ? L.s("menuReady") : L.s("menuAccess")), nil)
        menu.addItem(.separator())
        add(L.s("modeAuto"), #selector(automatic), checked: !engine.manual)
        add(L.s("modeManual"), #selector(manual), checked: engine.manual)
        menu.addItem(.separator())
        add(L.s("menuSwitch"), #selector(toggleLayout))
        add(engine.manual ? L.s("controlLayout") : L.s("controlUndo"), nil)
        add(L.s("manualReplace"), nil)
        menu.addItem(.separator())
        add(L.s("sound"), #selector(toggleSound), checked: Sound.enabled)
        menu.addItem(.separator())
        add(L.s("languageHeader"), nil)
        for language in InterfaceLanguage.allCases {
            let entry = menu.addItem(withTitle: language.nativeName, action: #selector(setInterfaceLanguage), keyEquivalent: "")
            entry.target = self
            entry.representedObject = language.rawValue
            entry.state = InterfaceLanguage.current == language ? .on : .off
        }
        menu.addItem(.separator())
        add(L.s("allowHeader"), nil)
        let candidates = Exclusions.candidates()
        if candidates.isEmpty {
            add(L.s("allowEmpty"), nil)
        } else {
            for app in candidates {
                let entry = menu.addItem(withTitle: app.name, action: #selector(toggleAllowedApp), keyEquivalent: "")
                entry.target = self
                entry.representedObject = app.id
                entry.state = Exclusions.allowedIDs.contains(app.id) ? .on : .off
            }
        }
        menu.addItem(.separator())
        add(paused ? L.s("resume") : L.s("pause"), #selector(pause))
        add(L.s("settings"), #selector(show))
        add(L.s("quit"), #selector(quit))
    }

    @objc private func automatic() { engine.manual = false; paused = false; refresh() }
    @objc private func manual() { engine.manual = true; paused = false; refresh() }
    @objc private func toggleLayout() { engine.reset(); Layout.toggle() }
    @objc private func pause() { paused.toggle(); refresh() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func setMode() { if modes.selectedSegment == 0 { automatic() } else { manual() } }
    @objc private func openAccess() {
        if paused { pause(); return }
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
        refresh()
    }

    @objc private func toggleSound() {
        Sound.enabled.toggle()
        refresh()
    }

    @objc private func setInterfaceLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let language = InterfaceLanguage(rawValue: raw) else { return }
        InterfaceLanguage.current = language
        refresh()
    }

    @objc private func toggleAllowedApp(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        Exclusions.toggleAllowed(id)
        engine.reset()
        refresh()
    }

    @objc private func setSound() {
        Sound.enabled = sound.state == .on
        refresh()
    }

    @objc private func setLayouts() {
        let choices: [(NSButton, Language)] = [(englishLayout, .en), (russianLayout, .ru), (spanishLayout, .es)]
        for (button, language) in choices {
            if !EnabledLanguages.set(language, enabled: button.state == .on) {
                NSSound.beep()
            }
        }
        engine.reset()
        refresh()
    }

    @objc private func setPace() {
        let index = pace.selectedSegment
        guard CorrectionPace.allCases.indices.contains(index) else { return }
        CorrectionPace.current = CorrectionPace.allCases[index]
        engine.reset()
        refresh()
    }

    @objc private func setSpelling() {
        SpellingFix.enabled = spelling.state == .on
        refresh()
    }

    @objc private func setDiagnostics() {
        Diagnostics.enabled = diagnostics.state == .on
        if !Diagnostics.enabled { Diagnostics.clear() }
        refresh()
    }

    @objc private func exportExceptionWords() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "exceptions.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? WordExceptions.list.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    @objc private func importExceptionWords() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url,
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        for line in text.split(whereSeparator: \.isNewline) { WordExceptions.add(String(line)) }
        refresh()
    }

    @objc private func addExceptionWord() {
        guard WordExceptions.add(exceptionField.stringValue) else { NSSound.beep(); return }
        exceptionField.stringValue = ""
        refresh()
    }

    @objc private func removeExceptionWord() {
        let row = exceptionsTable.selectedRow
        guard row >= 0, row < WordExceptions.list.count else { return }
        WordExceptions.remove(WordExceptions.list[row])
        refresh()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { WordExceptions.list.count }

    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        WordExceptions.list[row]
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        removeException.isEnabled = exceptionsTable.selectedRow >= 0
    }

    @objc private func toggleLogin() {
        do {
            if login.state == .on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { NSAlert(error: error).runModal() }
        refresh()
    }

    @objc private func show() {
        refresh()
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
                guard let self, self.window.isVisible else { timer.invalidate(); self?.timer = nil; return }
                if !self.engine.active && !self.paused { self.refresh() }
            }
        }
    }

    private func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 478, height: 888),
                          styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = L.s("brand")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        let box = window.contentView!
        func place(_ view: NSView, _ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            view.frame = NSRect(x: x, y: box.bounds.height - top - height, width: width, height: height)
            box.addSubview(view)
        }
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        place(icon, 22, 32, 68, 68)
        titleLabel.font = .systemFont(ofSize: 26, weight: .bold)
        place(titleLabel, 100, 37, 340, 34)
        status.font = .systemFont(ofSize: 13, weight: .medium)
        place(status, 100, 73, 350, 21)
        hint.textColor = .secondaryLabelColor
        place(hint, 30, 111, 418, 58)
        action.bezelStyle = .rounded
        action.target = self
        action.action = #selector(openAccess)
        action.keyEquivalent = "\r"
        place(action, 24, 166, 242, 34)
        let rule = NSBox()
        rule.boxType = .separator
        place(rule, 30, 211, 418, 1)
        modes.target = self
        modes.action = #selector(setMode)
        modes.segmentDistribution = .fillEqually
        place(modes, 28, 230, 422, 30)
        place(descriptionLabel, 30, 274, 418, 56)
        example.font = .systemFont(ofSize: 15)
        example.bezelStyle = .roundedBezel
        example.isAutomaticTextCompletionEnabled = false
        place(example, 28, 340, 422, 32)
        login.target = self
        login.action = #selector(toggleLogin)
        place(login, 28, 393, 400, 22)
        sound.target = self
        sound.action = #selector(setSound)
        place(sound, 28, 418, 400, 22)
        layoutsTitle.font = .systemFont(ofSize: 13, weight: .medium)
        place(layoutsTitle, 30, 448, 418, 18)
        for button in [englishLayout, russianLayout, spanishLayout] {
            button.target = self
            button.action = #selector(setLayouts)
        }
        place(englishLayout, 28, 470, 130, 22)
        place(russianLayout, 168, 470, 130, 22)
        place(spanishLayout, 308, 470, 140, 22)
        paceTitle.font = .systemFont(ofSize: 13, weight: .medium)
        place(paceTitle, 30, 500, 418, 18)
        pace.target = self
        pace.action = #selector(setPace)
        pace.segmentDistribution = .fillEqually
        place(pace, 28, 522, 422, 28)
        spelling.target = self
        spelling.action = #selector(setSpelling)
        place(spelling, 28, 558, 400, 22)
        diagnostics.target = self
        diagnostics.action = #selector(setDiagnostics)
        place(diagnostics, 28, 582, 400, 22)
        exceptionsTitle.font = .systemFont(ofSize: 13, weight: .medium)
        place(exceptionsTitle, 30, 614, 418, 18)
        exceptionsHint.font = .systemFont(ofSize: 12)
        exceptionsHint.textColor = .secondaryLabelColor
        place(exceptionsHint, 30, 634, 418, 32)
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("word"))
        column.width = 400
        exceptionsTable.addTableColumn(column)
        exceptionsTable.headerView = nil
        exceptionsTable.delegate = self
        exceptionsTable.dataSource = self
        exceptionsTable.allowsEmptySelection = true
        exceptionsTable.rowHeight = 20
        exceptionsScroll.documentView = exceptionsTable
        exceptionsScroll.hasVerticalScroller = true
        exceptionsScroll.borderType = .bezelBorder
        exceptionsScroll.drawsBackground = true
        place(exceptionsScroll, 28, 670, 422, 72)
        exceptionField.placeholderString = L.s("exceptionPlaceholder")
        exceptionField.font = .systemFont(ofSize: 13)
        exceptionField.target = self
        exceptionField.action = #selector(addExceptionWord)
        place(exceptionField, 28, 752, 168, 24)
        addException.bezelStyle = .rounded
        addException.target = self
        addException.action = #selector(addExceptionWord)
        place(addException, 202, 750, 78, 28)
        removeException.bezelStyle = .rounded
        removeException.target = self
        removeException.action = #selector(removeExceptionWord)
        removeException.isEnabled = false
        place(removeException, 284, 750, 78, 28)
        importWords.bezelStyle = .rounded
        importWords.target = self
        importWords.action = #selector(importExceptionWords)
        place(importWords, 366, 750, 84, 28)
        exportWords.bezelStyle = .rounded
        exportWords.target = self
        exportWords.action = #selector(exportExceptionWords)
        place(exportWords, 28, 786, 100, 28)
        foot.font = .systemFont(ofSize: 12)
        foot.textColor = .secondaryLabelColor
        place(foot, 30, 824, 418, 40)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
