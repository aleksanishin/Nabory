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
        "actionCheck": [.en: "Check again", .ru: "Проверить снова", .es: "Comprobar de nuevo"],
        "actionAccess": [.en: "Open access settings…", .ru: "Открыть настройки доступа…", .es: "Abrir ajustes de acceso…"],
        "modeAuto": [.en: "Automatic", .ru: "Автоматически", .es: "Automático"],
        "modeManual": [.en: "Manual only", .ru: "Только вручную", .es: "Solo manual"],
        "descManual": [.en: "Press Control once to switch the layout. The text stays the same. To replace the last word, press Control-Option-Space.", .ru: "Нажмите Control один раз, чтобы сменить раскладку. Текст останется прежним. Для замены последнего слова нажмите Control-Option-Пробел.", .es: "Pulse Control una vez para cambiar la distribución. El texto no cambia. Para sustituir la última palabra, pulse Control-Opción-Espacio."],
        "descAuto": [.en: "Nabory corrects a word while you type. Press Control once to undo the change. To replace a word by hand, press Control-Option-Space.", .ru: "Nabory исправляет слово при наборе. Нажмите Control один раз, чтобы отменить замену. Для ручной замены слова нажмите Control-Option-Пробел.", .es: "Nabory corrige la palabra mientras escribe. Pulse Control una vez para deshacer el cambio. Para sustituir una palabra a mano, pulse Control-Opción-Espacio."],
        "exampleManual": [.en: "Try pressing Control", .ru: "Попробуйте нажать Control", .es: "Pruebe a pulsar Control"],
        "exampleAuto": [.en: "ghbdtn → привет, руддщ → hello, рщдф → hola", .ru: "ghbdtn → привет, руддщ → hello, рщдф → hola", .es: "ghbdtn → привет, руддщ → hello, рщдф → hola"],
        "login": [.en: "Launch at login", .ru: "Запускать при входе в систему", .es: "Abrir al iniciar sesión"],
        "sound": [.en: "Sound when the layout changes", .ru: "Звук при смене раскладки", .es: "Sonido al cambiar la distribución"],
        "exceptionsTitle": [.en: "Exception words", .ru: "Слова-исключения", .es: "Palabras exceptuadas"],
        "exceptionsHint": [.en: "An undone word is remembered. You can also add your own.", .ru: "После отмены слово запоминается само. Можно добавить своё.", .es: "Una palabra deshecha se recuerda. También puede añadir la suya."],
        "exceptionPlaceholder": [.en: "Word to leave unchanged", .ru: "Слово без автоисправления", .es: "Palabra sin corrección"],
        "add": [.en: "Add", .ru: "Добавить", .es: "Añadir"],
        "remove": [.en: "Remove", .ru: "Удалить", .es: "Quitar"],
        "footer": [.en: "Passwords stay excluded. Other apps can be allowed in the menu.", .ru: "Пароли всегда исключены. Другие программы можно разрешить в меню.", .es: "Las contraseñas siguen excluidas. Otras apps se permiten en el menú."],
        "menuPaused": [.en: "Paused", .ru: "Пауза", .es: "Pausa"],
        "menuReady": [.en: "ABC · Russian · Spanish", .ru: "ABC · Русская · Испанская", .es: "ABC · Rusa · Española"],
        "menuAccess": [.en: "Needs access", .ru: "Нужен доступ", .es: "Falta acceso"],
        "menuSwitch": [.en: "Switch layout", .ru: "Переключить раскладку", .es: "Cambiar distribución"],
        "controlUndo": [.en: "Control: undo the change", .ru: "Control: отменить замену", .es: "Control: deshacer el cambio"],
        "controlLayout": [.en: "Control: switch layout", .ru: "Control: сменить раскладку", .es: "Control: cambiar distribución"],
        "manualReplace": [.en: "Control-Option-Space: replace the word", .ru: "Control-Option-Пробел: заменить слово", .es: "Control-Opción-Espacio: sustituir la palabra"],
        "allowHeader": [.en: "Also allow in", .ru: "Разрешить ещё в", .es: "Permitir también en"],
        "allowEmpty": [.en: "No apps to allow", .ru: "Нет программ для разрешения", .es: "No hay apps que permitir"],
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
        "diagnostics": [.en: "Write a local decision log", .ru: "Вести локальный журнал решений", .es: "Guardar un registro local"],
        "exportWords": [.en: "Export", .ru: "Экспорт", .es: "Exportar"],
        "importWords": [.en: "Import", .ru: "Импорт", .es: "Importar"],
        "langEnglish": [.en: "English", .ru: "Английский", .es: "Inglés"],
        "langRussian": [.en: "Russian", .ru: "Русский", .es: "Ruso"],
        "langSpanish": [.en: "Spanish", .ru: "Испанский", .es: "Español"]
    ]
}
