import OSLog

enum Log {
    private static let subsystem = "com.example.padcontrol"

    static let app = Logger(subsystem: subsystem, category: "app")
    static let store = Logger(subsystem: subsystem, category: "store")
    static let input = Logger(subsystem: subsystem, category: "input")
    static let engine = Logger(subsystem: subsystem, category: "engine")
    static let actions = Logger(subsystem: subsystem, category: "actions")
    static let layouts = Logger(subsystem: subsystem, category: "layouts")
    static let ui = Logger(subsystem: subsystem, category: "ui")
    static let permissions = Logger(subsystem: subsystem, category: "permissions")
}
