import Foundation

enum InterfaceLanguage: String, CaseIterable {
    case en, ru, es

    static var current: InterfaceLanguage {
        get { InterfaceLanguage(rawValue: UserDefaults.standard.string(forKey: "uiLanguage") ?? "") ?? .en }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "uiLanguage") }
    }

    var nativeName: String {
        switch self {
        case .en: return "English"
        case .ru: return "Русский"
        case .es: return "Español"
        }
    }
}

enum L {
    static func s(_ key: String) -> String {
        table[key]?[InterfaceLanguage.current] ?? table[key]?[.en] ?? key
    }

    private static let table: [String: [InterfaceLanguage: String]] = [
        "brand": [.en: "Nabory", .ru: "Nabory", .es: "Nabory"],
        "statusPaused": [.en: "Paused", .ru: "На паузе", .es: "En pausa"],
        "statusWorking": [.en: "Nabory is running", .ru: "Nabory работает", .es: "Nabory está activa"],
        "statusRestart": [.en: "Restart Nabory", .ru: "Перезапустите Nabory", .es: "Reinicie Nabory"],
        "statusAccess": [.en: "Accessibility access is required", .ru: "Нужен доступ к управлению Mac", .es: "Se necesita acceso de accesibilidad"],
        "hintPaused": [.en: "To start handling keys again, turn pause off.", .ru: "Чтобы снова включить обработку клавиш, снимите паузу.", .es: "Para volver a procesar las teclas, quite la pausa."],
        "hintAccess": [.en: "In Privacy & Security, Accessibility, turn on Nabory. If it is missing, add it with +.", .ru: "В разделе «Конфиденциальность и безопасность» → «Универсальный доступ» включите Nabory. Если её нет в списке, добавьте через «+».", .es: "En Privacidad y seguridad, Accesibilidad, active Nabory. Si no aparece, añádala con +."],
        "hintRestart": [.en: "Access is already granted. Quit the app from the menu and open it again.", .ru: "Доступ уже выдан. Закройте приложение через меню и откройте его снова.", .es: "El acceso ya está concedido. Cierre la app desde el menú y ábrala de nuevo."],
        "hintConflict": [.en: "Another switcher is running. Quit Punto or Caramba to avoid double corrections.", .ru: "Запущен ещё один переключатель. Завершите Punto или Caramba, чтобы избежать двойных исправлений.", .es: "Hay otro conmutador en marcha. Cierre Punto o Caramba para evitar correcciones dobles."],
        "hintReady": [.en: "Layouts ABC, Russian, and Spanish. Corrections stay on this Mac, with no typing history or clipboard.", .ru: "Раскладки ABC, «Русская» и «Испанская». Исправления выполняются локально, без истории набора и буфера обмена.", .es: "Distribuciones ABC, rusa y española. Las correcciones se quedan en este Mac, sin historial de escritura ni portapapeles."],
        "actionResume": [.en: "Resume", .ru: "Продолжить", .es: "Reanudar"],
        "actionCheck": [.en: "Check again", .ru: "Проверить", .es: "Comprobar"],
        "actionAccess": [.en: "Grant access…", .ru: "Дать доступ…", .es: "Dar acceso…"],
        "modeAuto": [.en: "Automatic", .ru: "Автоматически", .es: "Automático"],
        "modeManual": [.en: "Manual only", .ru: "Только вручную", .es: "Solo manual"],
        "descManual": [.en: "%@ switches the layout. %@ replaces the last word or selection.", .ru: "%@ меняет раскладку. %@ заменяет слово или выделение.", .es: "%@ cambia la distribución. %@ sustituye la palabra o la selección."],
        "descAuto": [.en: "Corrects words as you type. %@ switches layouts. %@ converts a word or selection.", .ru: "Автозамена при наборе. %@ меняет раскладку. %@ исправляет слово или выделение.", .es: "Corrige al escribir. %@ cambia la distribución. %@ convierte una palabra o la selección."],
        "exampleManual": [.en: "Try pressing %@", .ru: "Попробуйте нажать %@", .es: "Pruebe a pulsar %@"],
        "exampleAuto": [.en: "ghbdtn → привет, руддщ → hello, рщдф → hola", .ru: "ghbdtn → привет, руддщ → hello, рщдф → hola", .es: "ghbdtn → привет, руддщ → hello, рщдф → hola"],
        "login": [.en: "Launch at login", .ru: "Запускать при входе в систему", .es: "Abrir al iniciar sesión"],
        "muteSound": [.en: "Mute sound", .ru: "Отключить звук", .es: "Desactivar sonido"],
        "enableSound": [.en: "Enable sound", .ru: "Включить звук", .es: "Activar sonido"],
        "sound": [.en: "Sound when the layout changes", .ru: "Звук при смене раскладки", .es: "Sonido al cambiar la distribución"],
        "exceptionsTitle": [.en: "Exception words", .ru: "Слова-исключения", .es: "Palabras exceptuadas"],
        "exceptionsHint": [.en: "A word is remembered after a second layout switch. You can also add your own.", .ru: "Слово запоминается после повторной смены раскладки. Можно добавить своё.", .es: "Una palabra se recuerda tras un segundo cambio de distribución. También puede añadir la suya."],
        "exceptionPlaceholder": [.en: "Word to leave unchanged", .ru: "Слово без автоисправления", .es: "Palabra sin corrección"],
        "add": [.en: "Add", .ru: "Добавить", .es: "Añadir"],
        "remove": [.en: "Remove", .ru: "Удалить", .es: "Quitar"],
        "footer": [.en: "Password fields are skipped. Disable apps in the menu.", .ru: "Поля паролей пропускаются. Исключения для приложений — в меню.", .es: "Se omiten los campos de contraseña. Excluye apps en el menú."],
        "menuPaused": [.en: "Paused", .ru: "Пауза", .es: "Pausa"],
        "menuReady": [.en: "ABC · Russian · Spanish", .ru: "ABC · Русская · Испанская", .es: "ABC · Rusa · Española"],
        "menuAccess": [.en: "Needs access", .ru: "Нужен доступ", .es: "Falta acceso"],
        "menuSwitch": [.en: "Switch layout", .ru: "Переключить раскладку", .es: "Cambiar distribución"],
        "manualReplace": [.en: "Convert word or selection", .ru: "Исправить слово или выделение", .es: "Convertir palabra o selección"],
        "undoAfterSwitch": [.en: "%@ after an automatic switch — undo", .ru: "%@ сразу после автосмены — отменить", .es: "%@ tras un cambio automático — deshacer"],
        "rememberAfterUndo": [.en: "%@ again — add word to exceptions", .ru: "%@ ещё раз — добавить слово в исключения", .es: "%@ otra vez — añadir palabra a excepciones"],
        "bothShifts": [.en: "Left Shift + Right Shift", .ru: "Левый Shift + правый Shift", .es: "Mayús izq. + Mayús der."],
        "replaceKey": [.en: "Double Shift", .ru: "Двойной Shift", .es: "Doble Shift"],
        "manualApps": [.en: "Manual Only in Apps", .ru: "Только вручную в приложениях", .es: "Solo manual en aplicaciones"],
        "secureInput": [.en: "Secure input is active", .ru: "Включён защищённый ввод", .es: "Entrada segura activa"],
        "noEditor": [.en: "Layout switching only", .ru: "Только смена раскладки", .es: "Solo cambio de distribución"],
        "appDisabled": [.en: "Disabled in this app", .ru: "Отключено в этом приложении", .es: "Desactivado en esta aplicación"],
        "disabledApps": [.en: "Disable in Apps", .ru: "Отключить в приложениях", .es: "Desactivar en aplicaciones"],
        "chooseApp": [.en: "Choose Apps…", .ru: "Выбрать приложения…", .es: "Elegir aplicaciones…"],
        "disable": [.en: "Disable Nabory", .ru: "Отключить Nabory", .es: "Desactivar Nabory"],
        "pause": [.en: "Pause", .ru: "Пауза", .es: "Pausa"],
        "resume": [.en: "Resume", .ru: "Продолжить", .es: "Reanudar"],
        "settings": [.en: "Settings and check…", .ru: "Настройки и проверка…", .es: "Ajustes y comprobación…"],
        "quit": [.en: "Quit Nabory", .ru: "Завершить Nabory", .es: "Salir de Nabory"],
        "languageHeader": [.en: "Interface language", .ru: "Язык интерфейса", .es: "Idioma de la interfaz"],
        "layoutsTitle": [.en: "Layouts to correct", .ru: "Какие раскладки исправлять", .es: "Distribuciones a corregir"],
        "paceTitle": [.en: "How eager", .ru: "Насколько смело", .es: "Qué tan decidido"],
        "paceCareful": [.en: "Careful", .ru: "Осторожно", .es: "Prudente"],
        "paceNormal": [.en: "Normal", .ru: "Обычно", .es: "Normal"],
        "paceBold": [.en: "Bold", .ru: "Смелее", .es: "Decidido"],
        "spelling": [.en: "Fix ordinary typos", .ru: "Исправлять обычные опечатки", .es: "Corregir erratas normales"],
        "yoFix": [.en: "Restore the letter ё", .ru: "Расставлять букву ё", .es: "Restaurar la letra ё"],
        "diagnostics": [.en: "Write a local decision log", .ru: "Вести локальный журнал решений", .es: "Guardar un registro local"],
        "exportWords": [.en: "Export", .ru: "Экспорт", .es: "Exportar"],
        "importWords": [.en: "Import", .ru: "Импорт", .es: "Importar"],
        "langEnglish": [.en: "English", .ru: "Английский", .es: "Inglés"],
        "langRussian": [.en: "Russian", .ru: "Русский", .es: "Ruso"],
        "langSpanish": [.en: "Spanish", .ru: "Испанский", .es: "Español"],
        "general": [.en: "General", .ru: "Основные", .es: "General"],
        "corrections": [.en: "Corrections", .ru: "Исправления", .es: "Correcciones"],
        "exceptions": [.en: "Exceptions", .ru: "Исключения", .es: "Excepciones"],
        "yoHint": [.en: "«все в порядке» → «всё в порядке». Keep «все люди».", .ru: "«все в порядке» → «всё в порядке». «все люди» без замены.", .es: "«все в порядке» → «всё в порядке». Se mantiene «все люди»."],
        "keysTitle": [.en: "Keys", .ru: "Клавиши", .es: "Teclas"],
        "keyMain": [.en: "Layout key", .ru: "Смена раскладки", .es: "Tecla"],
        "keyHint": [.en: "Right after an automatic switch, press the key to undo it. Press again to add the word to exceptions.", .ru: "Сразу после автосмены нажмите эту клавишу, чтобы вернуть слово. Нажмите ещё раз, чтобы добавить его в исключения.", .es: "Tras un cambio automático, pulse la tecla para deshacerlo. Pulse de nuevo para añadir la palabra a las excepciones."],
        "keyChange": [.en: "Change", .ru: "Изменить", .es: "Cambiar"],
        "keyPress": [.en: "Press…", .ru: "Нажмите…", .es: "Pulse…"],
        "keyReset": [.en: "Reset", .ru: "Сбросить", .es: "Restablecer"],
        "keyCustom": [.en: "Custom shortcut", .ru: "Своё сочетание", .es: "Atajo propio"]
    ]
}
