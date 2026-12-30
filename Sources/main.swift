import AppKit
import Carbon
import ServiceManagement
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    private let engine = Engine()
    private let menu = NSMenu()
    private var item: NSStatusItem!
    private var window: NSWindow!
    private var settingsScroll: NSScrollView!
    private let settingsContentHeight: CGFloat = 458
    private let tabKeys = ["general", "corrections", "keysTitle", "exceptions"]
    private let tabs = NSSegmentedControl()
    private let pages = NSTabView()
    private let yoHint = NSTextField(labelWithString: "")
    private let shortcutLabels = (0..<3).map { _ in NSTextField(labelWithString: "") }
    private let shortcutValues = (0..<3).map { _ in NSTextField(labelWithString: "") }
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
    private let languageLabel = NSTextField(labelWithString: "")
    private let languagePopup = NSPopUpButton()
    private let keysTitle = NSTextField(labelWithString: "")
    private let keyLabel = NSTextField(labelWithString: "")
    private let keyHint = NSTextField(wrappingLabelWithString: "")
    private let layoutPopup = NSPopUpButton()
    private let layoutChange = NSButton(title: "Change", target: nil, action: nil)
    private let keysReset = NSButton(title: "Reset", target: nil, action: nil)
    private var keyMonitor: Any?
    private var globalKeyMonitor: Any?
    private var recordingSlot: String?
    private var pendingTap: TapKey?
    private let layoutsTitle = NSTextField(labelWithString: "")
    private let englishLayout = NSButton(checkboxWithTitle: "English", target: nil, action: nil)
    private let russianLayout = NSButton(checkboxWithTitle: "Russian", target: nil, action: nil)
    private let spanishLayout = NSButton(checkboxWithTitle: "Spanish", target: nil, action: nil)
    private let paceTitle = NSTextField(labelWithString: "")
    private let pace = NSSegmentedControl(labels: ["Careful", "Normal", "Bold"], trackingMode: .selectOne, target: nil, action: nil)
    private let spelling = NSButton(checkboxWithTitle: "Fix ordinary typos", target: nil, action: nil)
    private let yoFix = NSButton(checkboxWithTitle: "Restore the letter ё", target: nil, action: nil)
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

    private func loadAppIcon() -> NSImage {
        // The system can still return the previous app icon after an in-place update.
        guard let file = Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
              let url = Bundle.main.url(forResource: file, withExtension: nil),
              let image = NSImage(contentsOf: url) else { return NSApp.applicationIconImage }
        return image
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let appIcon = loadAppIcon()
        NSApp.applicationIconImage = appIcon
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menuIcon = appIcon.copy() as! NSImage
        menuIcon.size = NSSize(width: 20, height: 20)
        item.button?.image = menuIcon
        item.button?.imagePosition = .imageLeading
        item.menu = menu
        menu.delegate = self
        menu.autoenablesItems = false
        buildWindow(appIcon: appIcon)
        engine.onPauseToggle = { [weak self] in self?.pause() }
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
        engine.paused = paused
        if !trusted {
            if engine.active { engine.stop() }
        } else if !engine.active {
            engine.start()
        }
        let ready = engine.active
        item.button?.title = paused ? "Ⅱ" : ready ? (engine.manual ? "•" : "") : "!"
        window.title = L.s("brand")
        titleLabel.stringValue = L.s("brand")
        status.stringValue = paused ? L.s("statusPaused") : ready ? L.s("statusWorking") :
            trusted ? L.s("statusRestart") : L.s("statusAccess")
        let state = ready && !paused ? L.s(engine.manual ? "modeManual" : "modeAuto") : status.stringValue
        let label = L.s("brand") + " · " + state
        item.button?.toolTip = label
        item.button?.setAccessibilityLabel(label)
        status.textColor = ready && !paused ? .systemGreen : .labelColor
        hint.stringValue = paused ? L.s("hintPaused") :
            !trusted ? L.s("hintAccess") :
            !ready ? L.s("hintRestart") :
            conflict ? L.s("hintConflict") :
            L.s("hintReady")
        action.title = paused ? L.s("actionResume") : trusted ? L.s("actionCheck") : L.s("actionAccess")
        action.isHidden = ready && !paused
        for (index, key) in tabKeys.enumerated() {
            tabs.setLabel(L.s(key), forSegment: index)
            pages.tabViewItem(at: index).label = L.s(key)
        }
        yoHint.stringValue = L.s("yoHint")
        modes.setLabel(L.s("modeAuto"), forSegment: 0)
        modes.setLabel(L.s("modeManual"), forSegment: 1)
        modes.selectedSegment = engine.manual ? 1 : 0
        descriptionLabel.stringValue = engine.manual
            ? String(format: L.s("descManual"), Hotkeys.layout.display, replacementKey)
            : String(format: L.s("descAuto"), Hotkeys.layout.display, replacementKey)
        example.placeholderString = engine.manual
            ? String(format: L.s("exampleManual"), Hotkeys.layout.display)
            : L.s("exampleAuto")
        refreshKeys()
        languageLabel.stringValue = L.s("languageHeader")
        if languagePopup.numberOfItems != InterfaceLanguage.allCases.count {
            languagePopup.removeAllItems()
            languagePopup.addItems(withTitles: InterfaceLanguage.allCases.map(\.nativeName))
        }
        languagePopup.selectItem(at: InterfaceLanguage.allCases.firstIndex(of: InterfaceLanguage.current) ?? 0)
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
        yoFix.title = L.s("yoFix")
        yoFix.state = YoFix.enabled ? .on : .off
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

    private var replacementKey: String {
        let shortcut = Hotkeys.replace
        return shortcut.doubleTap ? L.s("replaceKey") : shortcut.display
    }

    private var menuStatusKey: String {
        if !engine.active { return "menuAccess" }
        if IsSecureEventInputEnabled() { return "secureInput" }
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier {
            if Exclusions.blocked(id) { return "appDisabled" }
            if Editor.protectedFocus(pid: app.processIdentifier) { return "secureInput" }
            if engine.layoutOnlyForCurrentApp { return "noEditor" }
            if Exclusions.manualIDs.contains(id.lowercased()) { return "modeManual" }
        }
        return engine.manual ? "modeManual" : "menuReady"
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
        let statusKey = menuStatusKey
        let shortcutsAvailable = !["appDisabled", "secureInput", "menuAccess"].contains(statusKey)
        add(L.s("brand") + "  ·  " + L.s(paused ? "menuPaused" : statusKey), nil)
        menu.addItem(.separator())
        add(L.s("modeAuto"), #selector(automatic), checked: !engine.manual)
        add(L.s("modeManual"), #selector(manual), checked: engine.manual)
        menu.addItem(.separator())
        if shortcutsAvailable {
            let layoutKey = Hotkeys.layout.display
            add(L.s("menuSwitch") + "  ·  " + layoutKey, #selector(toggleLayout))
            if statusKey != "noEditor" {
                add(L.s("manualReplace") + "  ·  " + replacementKey, #selector(replaceFromMenu))
            }
            if statusKey == "menuReady" && !paused {
                add(String(format: L.s("undoAfterSwitch"), layoutKey), nil)
                add(String(format: L.s("rememberAfterUndo"), layoutKey), nil)
            }
            menu.addItem(.separator())
        }
        add(L.s(Sound.enabled ? "muteSound" : "enableSound"), #selector(toggleSound))
        menu.addItem(.separator())
        addAppRules(to: menu, manual: true)
        addAppRules(to: menu, manual: false)
        menu.addItem(.separator())
        let pauseTitle = L.s(paused ? "resume" : "pause")
        add(shortcutsAvailable ? pauseTitle + "  ·  " + L.s("bothShifts") : pauseTitle, #selector(pause))
        add(L.s("settings"), #selector(show))
        add(L.s("quit"), #selector(quit))
    }

    private func addAppRules(to menu: NSMenu, manual: Bool) {
        let selected = manual ? Exclusions.manualIDs : Exclusions.disabledIDs
        let title = L.s(manual ? "manualApps" : "disabledApps") + (selected.isEmpty ? "" : " (\(selected.count))")
        let apps = NSMenu(title: title)
        let parent = menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
        parent.submenu = apps
        let choose = apps.addItem(withTitle: L.s("chooseApp"), action: #selector(chooseApps(_:)), keyEquivalent: "")
        choose.target = self
        choose.tag = manual ? 1 : 0
        var lastChecked: Bool?
        for app in Exclusions.candidates(prioritizing: selected) {
            let checked = selected.contains(app.id)
            if lastChecked != checked { apps.addItem(.separator()) }
            lastChecked = checked
            let entry = apps.addItem(withTitle: app.name, action: #selector(toggleAppRule), keyEquivalent: "")
            entry.target = self
            entry.tag = choose.tag
            entry.representedObject = app.id
            entry.state = checked ? .on : .off
        }
    }

    @objc private func automatic() { engine.manual = false; paused = false; refresh() }
    @objc private func manual() { engine.manual = true; paused = false; refresh() }
    @objc private func replaceFromMenu() {
        guard let owner = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        DispatchQueue.main.async { [weak self] in self?.engine.replaceFromMenu(owner: owner) }
    }
    @objc private func toggleLayout() {
        guard let app = NSWorkspace.shared.frontmostApplication,
              !Exclusions.blocked(app.bundleIdentifier ?? ""),
              !Editor.protectedFocus(pid: app.processIdentifier) else { return }
        engine.reset()
        Layout.toggle()
    }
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
        if Sound.enabled { Sound.play() }
        refresh()
    }

    @objc private func toggleAppRule(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        if sender.tag == 1 { Exclusions.setManual(sender.state != .on, for: id) }
        else { Exclusions.setDisabled(sender.state != .on, for: id) }
        engine.reset()
    }

    @objc private func chooseApps(_ sender: NSMenuItem) {
        let manual = sender.tag == 1
        let panel = NSOpenPanel()
        panel.title = L.s(manual ? "manualApps" : "disabledApps")
        panel.prompt = L.s(manual ? "modeManual" : "disable")
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier {
                if manual { Exclusions.setManual(true, for: id) }
                else { Exclusions.setDisabled(true, for: id) }
            }
        }
        engine.reset()
    }

    private func refreshKeys() {
        keysTitle.stringValue = L.s("keysTitle")
        keyLabel.stringValue = L.s("keyMain")
        keyHint.stringValue = L.s("keyHint")
        for (i, title) in ["menuSwitch", "manualReplace", "pause"].enumerated() {
            shortcutLabels[i].stringValue = L.s(title)
        }
        for (i, value) in [Hotkeys.layout.display, replacementKey, L.s("bothShifts")].enumerated() {
            shortcutValues[i].stringValue = value
        }
        keysReset.title = L.s("keyReset")
        layoutChange.title = recordingSlot == "layout" ? L.s("keyPress") : L.s("keyChange")
        let titles = ["Control", "Option", "Command", "Caps Lock", L.s("keyCustom")]
        if layoutPopup.numberOfItems != titles.count {
            layoutPopup.removeAllItems()
            layoutPopup.addItems(withTitles: titles)
        } else {
            layoutPopup.item(at: 4)?.title = L.s("keyCustom")
        }
        if recordingSlot == "layout" {
            layoutPopup.item(at: 4)?.title = L.s("keyPress")
            layoutPopup.selectItem(at: 4)
        } else {
            switch Hotkeys.layout.tap {
            case .control: layoutPopup.selectItem(at: 0)
            case .option: layoutPopup.selectItem(at: 1)
            case .command: layoutPopup.selectItem(at: 2)
            case .caps: layoutPopup.selectItem(at: 3)
            case nil:
                layoutPopup.item(at: 4)?.title = Hotkeys.layout.display
                layoutPopup.selectItem(at: 4)
            }
            if Hotkeys.layout.tap != nil { layoutPopup.item(at: 4)?.title = L.s("keyCustom") }
        }
        layoutChange.isHidden = recordingSlot != "layout" && Hotkeys.layout.tap != nil
    }

    @objc private func chooseLayoutKey() {
        let choice: Hotkey?
        switch layoutPopup.indexOfSelectedItem {
        case 0: choice = Hotkey(tap: .control)
        case 1: choice = Hotkey(tap: .option)
        case 2: choice = Hotkey(tap: .command)
        case 3: choice = Hotkey(tap: .caps)
        default:
            startRecording("layout")
            return
        }
        guard let choice, !Hotkeys.conflictsWithReplace(choice) else {
            NSSound.beep()
            refresh()
            return
        }
        setMainKey(choice)
    }

    @objc private func recordLayoutKey() { startRecording("layout") }

    @objc private func chooseInterfaceLanguage() {
        let index = languagePopup.indexOfSelectedItem
        guard InterfaceLanguage.allCases.indices.contains(index) else { return }
        InterfaceLanguage.current = InterfaceLanguage.allCases[index]
        refresh()
    }

    private func setMainKey(_ choice: Hotkey) {
        Hotkeys.layout = choice
        Hotkeys.undo = choice
        engine.reset()
        refresh()
    }

    @objc private func resetKeys() {
        stopRecording()
        Hotkeys.reset()
        engine.reset()
        refresh()
    }

    private func startRecording(_ slot: String) {
        stopRecording()
        recordingSlot = slot
        Hotkeys.recording = true
        refreshKeys()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            self?.capture(event)
            return nil
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            self?.capture(event)
        }
    }

    private func stopRecording() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let globalKeyMonitor { NSEvent.removeMonitor(globalKeyMonitor) }
        keyMonitor = nil
        globalKeyMonitor = nil
        recordingSlot = nil
        pendingTap = nil
        Hotkeys.recording = false
    }

    private func capture(_ event: NSEvent) {
        guard let slot = recordingSlot else { return }
        if event.type == .keyDown && event.keyCode == 53 {
            stopRecording()
            refresh()
            return
        }
        if event.type == .flagsChanged {
            let code = Int64(event.keyCode)
            if code == 57 {
                commit(Hotkey(tap: .caps), slot: slot)
                return
            }
            let tap: TapKey?
            if TapKey.control.keyCodes.contains(code) { tap = .control }
            else if TapKey.option.keyCodes.contains(code) { tap = .option }
            else if TapKey.command.keyCodes.contains(code) { tap = .command }
            else { tap = nil }
            guard let tap else { return }
            let down: Bool
            switch tap {
            case .control: down = event.modifierFlags.contains(.control)
            case .option: down = event.modifierFlags.contains(.option)
            case .command: down = event.modifierFlags.contains(.command)
            case .caps: down = false
            }
            if down {
                pendingTap = tap
                return
            }
            let flags = event.modifierFlags
            let busy = flags.contains(.control) || flags.contains(.option) || flags.contains(.command) || flags.contains(.shift)
            if pendingTap == tap && !busy { commit(Hotkey(tap: tap), slot: slot) }
            return
        }
        guard event.type == .keyDown else { return }
        pendingTap = nil
        let flags = CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
        guard let chosen = Hotkey.chord(key: Int64(event.keyCode), flags: flags) else { return }
        commit(chosen, slot: slot)
    }

    private func commit(_ chosen: Hotkey, slot: String) {
        guard !Hotkeys.conflictsWithReplace(chosen) else {
            NSSound.beep()
            pendingTap = nil
            return
        }
        stopRecording()
        setMainKey(chosen)
    }

    func windowWillClose(_ notification: Notification) {
        stopRecording()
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

    @objc private func setYoFix() {
        YoFix.enabled = yoFix.state == .on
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
        fitWindow()
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        scrollSettingsToTop()
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] timer in
                guard let self, self.window.isVisible else { timer.invalidate(); self?.timer = nil; return }
                if !self.engine.active && !self.paused { self.refresh() }
            }
        }
    }

    private func fitWindow() {
        let screen = window.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let height = min(settingsContentHeight, visible.height - 16)
        var frame = window.frame
        let top = frame.maxY
        frame.size.height = height
        frame.origin.y = top - height
        if frame.maxY > visible.maxY { frame.origin.y = visible.maxY - height }
        if frame.minY < visible.minY { frame.origin.y = visible.minY }
        if frame.minX < visible.minX { frame.origin.x = visible.minX }
        if frame.maxX > visible.maxX { frame.origin.x = visible.maxX - frame.width }
        window.setFrame(frame, display: true)
    }

    private func scrollSettingsToTop() {
        guard let scroll = settingsScroll, let document = scroll.documentView else { return }
        let y = max(0, document.bounds.height - scroll.contentView.bounds.height)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    func windowDidChangeScreen(_ notification: Notification) {
        guard window.isVisible else { return }
        fitWindow()
    }

    @objc private func switchTab() {
        guard tabKeys.indices.contains(tabs.selectedSegment) else { return }
        window.makeFirstResponder(nil)
        if recordingSlot != nil { stopRecording(); refreshKeys() }
        pages.selectTabViewItem(at: tabs.selectedSegment)
        window.recalculateKeyViewLoop()
        scrollSettingsToTop()
    }

    private func buildWindow(appIcon: NSImage) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 478, height: settingsContentHeight),
                          styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = L.s("brand")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        let box = NSView(frame: NSRect(x: 0, y: 0, width: 478, height: settingsContentHeight))
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 478, height: settingsContentHeight))
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.documentView = box
        scroll.autoresizingMask = [.width, .height]
        window.contentView = scroll
        settingsScroll = scroll
        var container = box
        func place(_ view: NSView, _ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            view.frame = NSRect(x: x, y: container.bounds.height - top - height, width: width, height: height)
            container.addSubview(view)
        }
        func separator(_ top: CGFloat) {
            let rule = NSBox()
            rule.boxType = .separator
            place(rule, 26, top, 426, 1)
        }
        func page(_ key: String) {
            let item = NSTabViewItem(identifier: key)
            container = NSView(frame: pages.contentRect)
            item.view = container
            pages.addTabViewItem(item)
        }
        let icon = NSImageView(image: appIcon)
        icon.imageScaling = .scaleProportionallyUpOrDown
        place(icon, 22, 26, 52, 52)
        titleLabel.font = .systemFont(ofSize: 21, weight: .semibold)
        place(titleLabel, 83, 28, 364, 27)
        status.font = .systemFont(ofSize: 12, weight: .medium)
        place(status, 84, 55, 225, 20)
        hint.textColor = .secondaryLabelColor
        hint.font = .systemFont(ofSize: 12)
        action.bezelStyle = .rounded
        action.target = self
        action.action = #selector(openAccess)
        action.keyEquivalent = "\r"
        place(action, 309, 38, 148, 32)
        tabs.segmentCount = tabKeys.count
        tabs.trackingMode = .selectOne
        tabs.segmentDistribution = .fillProportionally
        tabs.selectedSegment = 0
        tabs.target = self
        tabs.action = #selector(switchTab)
        place(tabs, 23, 86, 432, 30)
        pages.tabViewType = .noTabsNoBorder
        pages.drawsBackground = false
        place(pages, 0, 130, 478, 328)

        page("general")
        descriptionLabel.textColor = .secondaryLabelColor
        descriptionLabel.font = .systemFont(ofSize: 12)
        modes.target = self
        modes.action = #selector(setMode)
        modes.segmentDistribution = .fillEqually
        place(modes, 23, 4, 432, 30)
        place(descriptionLabel, 26, 42, 426, 35)
        example.font = .systemFont(ofSize: 15)
        example.bezelStyle = .roundedBezel
        example.isAutomaticTextCompletionEnabled = false
        place(example, 25, 85, 428, 30)
        separator(132)
        login.target = self
        login.action = #selector(toggleLogin)
        place(login, 24, 148, 430, 22)
        sound.target = self
        sound.action = #selector(toggleSound)
        place(sound, 24, 177, 430, 22)
        languageLabel.font = .systemFont(ofSize: 13)
        place(languageLabel, 26, 215, 200, 20)
        languagePopup.target = self
        languagePopup.action = #selector(chooseInterfaceLanguage)
        place(languagePopup, 277, 210, 178, 28)
        separator(251)
        place(hint, 26, 266, 426, 53)

        page("corrections")
        layoutsTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        place(layoutsTitle, 26, 8, 425, 20)
        for button in [englishLayout, russianLayout, spanishLayout] {
            button.target = self
            button.action = #selector(setLayouts)
        }
        place(englishLayout, 24, 35, 135, 22)
        place(russianLayout, 170, 35, 135, 22)
        place(spanishLayout, 314, 35, 140, 22)
        paceTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        place(paceTitle, 26, 80, 425, 20)
        pace.target = self
        pace.action = #selector(setPace)
        pace.segmentDistribution = .fillEqually
        place(pace, 23, 105, 432, 29)
        spelling.target = self
        spelling.action = #selector(setSpelling)
        place(spelling, 24, 157, 430, 22)
        yoFix.target = self
        yoFix.action = #selector(setYoFix)
        place(yoFix, 24, 190, 430, 22)
        yoHint.font = .systemFont(ofSize: 12)
        yoHint.textColor = .secondaryLabelColor
        place(yoHint, 46, 218, 406, 20)
        separator(254)
        diagnostics.target = self
        diagnostics.action = #selector(setDiagnostics)
        place(diagnostics, 24, 273, 430, 22)

        page("keysTitle")
        keysTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        place(keysTitle, 26, 8, 260, 20)
        keysReset.bezelStyle = .rounded
        keysReset.target = self
        keysReset.action = #selector(resetKeys)
        place(keysReset, 349, 2, 106, 28)
        keyLabel.font = .systemFont(ofSize: 13)
        place(keyLabel, 26, 52, 132, 21)
        layoutPopup.target = self
        layoutPopup.action = #selector(chooseLayoutKey)
        place(layoutPopup, 162, 46, 169, 28)
        layoutChange.bezelStyle = .rounded
        layoutChange.target = self
        layoutChange.action = #selector(recordLayoutKey)
        place(layoutChange, 340, 46, 115, 28)
        keyHint.font = .systemFont(ofSize: 12)
        keyHint.textColor = .secondaryLabelColor
        place(keyHint, 26, 88, 425, 42)
        separator(138)
        for i in shortcutLabels.indices {
            let top = CGFloat(156 + i * 48)
            let value = shortcutValues[i]
            value.font = .systemFont(ofSize: 13, weight: .medium)
            value.alignment = .right
            place(shortcutLabels[i], 26, top, 239, 21)
            place(value, 267, top, 185, 21)
            if i < 2 { separator(top + 31) }
        }

        page("exceptions")
        exceptionsTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        place(exceptionsTitle, 26, 8, 425, 20)
        exceptionsHint.font = .systemFont(ofSize: 12)
        exceptionsHint.textColor = .secondaryLabelColor
        place(exceptionsHint, 26, 32, 426, 34)
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("word"))
        column.width = 398
        column.resizingMask = .autoresizingMask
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
        place(exceptionsScroll, 26, 74, 426, 116)
        exceptionField.placeholderString = L.s("exceptionPlaceholder")
        exceptionField.font = .systemFont(ofSize: 13)
        exceptionField.target = self
        exceptionField.action = #selector(addExceptionWord)
        place(exceptionField, 26, 201, 222, 25)
        addException.bezelStyle = .rounded
        addException.target = self
        addException.action = #selector(addExceptionWord)
        place(addException, 255, 199, 97, 28)
        removeException.bezelStyle = .rounded
        removeException.target = self
        removeException.action = #selector(removeExceptionWord)
        removeException.isEnabled = false
        place(removeException, 355, 199, 100, 28)
        importWords.bezelStyle = .rounded
        importWords.target = self
        importWords.action = #selector(importExceptionWords)
        place(importWords, 23, 240, 111, 28)
        exportWords.bezelStyle = .rounded
        exportWords.target = self
        exportWords.action = #selector(exportExceptionWords)
        place(exportWords, 137, 240, 111, 28)
        foot.font = .systemFont(ofSize: 12)
        foot.textColor = .secondaryLabelColor
        place(foot, 26, 282, 426, 36)
        pages.selectTabViewItem(at: 0)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
