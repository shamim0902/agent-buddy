import Foundation
import ServiceManagement
import os

/// Starts Agent Buddy when you log in (System Settings ▸ General ▸ Login Items).
enum LaunchAtLogin {
    private static let log = Logger(subsystem: "com.hshamim.agentbuddy", category: "login")

    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log.notice("launch at login \(on ? "on" : "off", privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
