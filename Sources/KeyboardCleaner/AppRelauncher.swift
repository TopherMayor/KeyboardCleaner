import AppKit

/// Relaunches the app in place.
///
/// macOS decides whether a process is Accessibility-trusted when it launches,
/// so a grant made while the app is running never takes effect — the classic
/// "I allowed it but it still doesn't work". Restarting is the actual fix, so
/// the app offers to do it instead of telling people to quit and reopen.
enum AppRelauncher {
    static func relaunch() {
        let url = Bundle.main.bundleURL
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true

        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                NSApp.terminate(nil)
            }
        }
    }
}
