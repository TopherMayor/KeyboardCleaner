import AppKit
import Foundation

/// Reads and flips the system-wide light/dark appearance.
///
/// macOS exposes no public API for setting the appearance, so this drives
/// System Events over Apple Events — the same route every menu bar theme
/// switcher uses. That needs one-time Automation consent, which is why
/// `toggle()` reports a human-readable reason when it's refused.
enum SystemAppearance {
    static var isDark: Bool {
        UserDefaults.standard
            .persistentDomain(forName: UserDefaults.globalDomain)?["AppleInterfaceStyle"] as? String == "Dark"
    }

    /// Notification macOS posts when the appearance changes, from any source.
    static let changedNotification = Notification.Name("AppleInterfaceThemeChangedNotification")

    /// Flips the appearance. Returns an error message on failure, `nil` on success.
    @discardableResult
    static func toggle() -> String? {
        set(dark: !isDark)
    }

    @discardableResult
    static func set(dark: Bool) -> String? {
        let source = """
        tell application "System Events"
            tell appearance preferences
                set dark mode to \(dark)
            end tell
        end tell
        """

        guard let script = NSAppleScript(source: source) else {
            return "Couldn’t build the appearance command."
        }

        var errorInfo: NSDictionary?
        script.executeAndReturnError(&errorInfo)

        guard let errorInfo else { return nil }

        let code = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
        // -1743: user hasn't granted Automation access; -600: System Events not running.
        if code == -1743 {
            return "Allow KeyboardCleaner to control System Events in System Settings → Privacy & Security → Automation."
        }
        let message = errorInfo[NSAppleScript.errorMessage] as? String
        return message ?? "Couldn’t change the system appearance."
    }
}
