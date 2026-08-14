import AppKit
import Foundation
import Observation

@Observable
final class AppState {
    static let onboardingKey = "kc.hasCompletedOnboarding"

    var isLocked = false
    var activeMode: LockMode = .cleaning
    /// Whether the current lock also blocks the pointer (baby mode, or cleaning
    /// with the "lock trackpad" option). Drives the "unlock only via shortcut" UI.
    var activePointerBlocked = false
    var isTrusted = AccessibilityManager.isTrusted
    var lockError: String?
    /// Set when the lock can't start even though macOS reports us as trusted —
    /// the grant only applies to a freshly launched process.
    var needsRestart = false

    /// Mirrors the system appearance so the toggle shows the right icon.
    var systemIsDark = SystemAppearance.isDark
    var appearanceError: String?
    var sessionStartedAt: Date?
    var elapsedSeconds: Int = 0
    var hasCompletedOnboarding: Bool
    var settings = AppSettings()

    private var timer: Timer?
    private let overlay = LockOverlayController()
    private let panic = PanicScreenController()
    private let bossHotKey = GlobalHotKey()

    static var needsOnboarding: Bool {
        !UserDefaults.standard.bool(forKey: onboardingKey)
    }

    init() {
        hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingKey)
        syncBlockerSettings()
        KeyboardBlocker.shared.onEmergencyUnlock = { [weak self] in
            self?.unlock()
        }
        bossHotKey.onPress = { [weak self] in
            self?.panic.toggle()
        }
        configureBossKey()
        refreshTrust()

        NotificationCenter.default.addObserver(
            forName: .keyboardCleanerPreferencesChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.settings.refreshLaunchAtLoginStatus()
            self?.syncBlockerSettings()
            self?.configureBossKey()
            self?.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingKey)
            self?.refreshTrust()
            self?.syncOverlay()
            self?.applyDockIconPreference()
        }

        // Keep the appearance toggle in sync however the theme was changed.
        DistributedNotificationCenter.default.addObserver(
            forName: SystemAppearance.changedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.systemIsDark = SystemAppearance.isDark
        }
    }

    /// Flip macOS between light and dark.
    func toggleSystemAppearance() {
        appearanceError = SystemAppearance.toggle()
        // The distributed notification can lag slightly; read it back directly.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.systemIsDark = SystemAppearance.isDark
        }
    }

    /// Register / unregister the global boss-key hotkey from current settings.
    func configureBossKey() {
        panic.shortcutLabel = settings.bossKeyShortcut.spacedDisplayString
        panic.style = settings.bossScreenStyle
        let chord = settings.bossKeyShortcut
        if settings.bossKeyEnabled, chord.isValid {
            bossHotKey.update(
                keyCode: chord.keyCode,
                control: chord.control,
                option: chord.option,
                shift: chord.shift,
                command: chord.command
            )
        } else {
            bossHotKey.unregister()
            panic.hide()
        }
    }

    func syncBlockerSettings() {
        KeyboardBlocker.shared.emergencyShortcut = settings.emergencyShortcut
        KeyboardBlocker.shared.emergencyUnlockEnabled = settings.emergencyUnlockEnabled
    }

    /// Reconcile the overlay with the current lock state and preference,
    /// so toggling the setting takes effect immediately, even mid-session.
    func syncOverlay() {
        guard isLocked, settings.showLockOverlay else {
            overlay.hide()
            return
        }
        overlay.show(state: self, mode: activeMode)
    }

    func completeOnboarding() {
        hasCompletedOnboarding = true
        UserDefaults.standard.set(true, forKey: Self.onboardingKey)
    }

    func resetOnboarding() {
        hasCompletedOnboarding = false
        UserDefaults.standard.set(false, forKey: Self.onboardingKey)
    }

    func refreshTrust() {
        isTrusted = AccessibilityManager.isTrusted
    }

    func requestPermission() {
        AccessibilityManager.requestTrust(prompt: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.refreshTrust()
        }
    }

    func openAccessibilitySettings() {
        AccessibilityManager.openSystemSettings()
    }

    /// Relaunch so a fresh process picks up the Accessibility grant.
    func restartApp() {
        if isLocked { unlock() }
        AppRelauncher.relaunch()
    }

    /// Menu-bar-only by default; a Dock icon is opt-in for discoverability.
    /// Skipped while onboarding is on screen so its window keeps focus.
    func applyDockIconPreference() {
        guard hasCompletedOnboarding else { return }
        NSApp.setActivationPolicy(settings.showDockIcon ? .regular : .accessory)
    }

    @discardableResult
    func lock(mode: LockMode = .cleaning) -> Bool {
        refreshTrust()
        syncBlockerSettings()
        guard isTrusted else {
            lockError = "Accessibility permission required. Grant access first."
            return false
        }

        let pointerBlocked = mode.blocksPointer
            || (mode == .cleaning && settings.lockTrackpadWhileCleaning)
        KeyboardBlocker.shared.blocksPointer = pointerBlocked
        guard KeyboardBlocker.shared.start() else {
            lockError = "Accessibility access hasn’t taken effect yet."
            needsRestart = true
            return false
        }

        activeMode = mode
        activePointerBlocked = pointerBlocked
        isLocked = true
        lockError = nil
        sessionStartedAt = Date()
        elapsedSeconds = 0
        startTimer()
        if settings.feedbackEnabled { Feedback.lock() }
        if settings.showLockOverlay { overlay.show(state: self, mode: mode) }
        return true
    }

    func unlock() {
        let wasLocked = isLocked
        KeyboardBlocker.shared.stop()
        KeyboardBlocker.shared.blocksPointer = false
        overlay.hide()
        isLocked = false
        activePointerBlocked = false
        stopTimer()
        sessionStartedAt = nil
        if wasLocked, settings.feedbackEnabled { Feedback.unlock() }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, let start = self.sessionStartedAt else { return }
            self.elapsedSeconds = Int(Date().timeIntervalSince(start))
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    var formattedElapsed: String {
        let m = elapsedSeconds / 60
        let s = elapsedSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var emergencyShortcutLabel: String {
        guard settings.emergencyUnlockEnabled else { return "Emergency unlock off" }
        return "Emergency unlock  \(settings.emergencyShortcut.spacedDisplayString)"
    }
}
