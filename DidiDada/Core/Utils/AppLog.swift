import Foundation
import os

enum AppLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.kian.dididada"
    private static let logger = Logger(subsystem: subsystem, category: "DidiDada")

    static func debug(_ message: @autoclosure () -> String) {
        #if DEBUG
        let text = message()
        print("[DidiDada] \(text)")
        logger.debug("\(text, privacy: .public)")
        #endif
    }

    static func error(_ message: @autoclosure () -> String) {
        let text = message()
        print("[DidiDada][ERROR] \(text)")
        logger.error("\(text, privacy: .public)")
    }
}
