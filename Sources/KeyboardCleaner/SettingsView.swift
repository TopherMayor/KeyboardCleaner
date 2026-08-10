import AppKit
import Carbon.HIToolbox
import SwiftUI

struct SettingsView: View {
    @Bindable var state: AppState
    var onBack: () -> Void

    @State private var recording: Recorder?
    @State private var recorderMonitor: Any?
    @State private var shortcutError: String?
    @State private var bossError: String?

    private enum Recorder { case emergency, boss }

    private var settings: AppSettings { state.settings }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 14)
                .padding(.bottom, 12)

            Divider().overlay(Palette.separator)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    launchSection
                    lockExperienceSection
                    bossSection
                    emergencySection
                    accessibilitySection
                }
                .padding(Metrics.gutter)
            }
        }
        .frame(width: Metrics.panelWidth)
        .background(PanelBackground())
        .onAppear {
            state.settings.refreshLaunchAtLoginStatus()
            state.refreshTrust()
            state.syncBlockerSettings()
        }
        .onDisappear { stopRecording() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Palette.card))
                    .overlay(Circle().strokeBorder(Palette.separator, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")

            VStack(alignment: .leading, spacing: 1) {
                Text("Settings")
                    .font(Typo.title)
                    .foregroundStyle(Palette.ink)
                Text("Modes, shortcuts & startup")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
            }

            Spacer()
        }
    }

    // MARK: - General

    private var launchSection: some View {
        SectionCard(title: "General", icon: "power") {
            SettingToggle(
                title: "Launch at login",
                subtitle: "Start KeyboardCleaner when you log in",
                isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.launchAtLogin = $0 }
                )
            )

            if let error = settings.launchAtLoginError {
                Text(error)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider().overlay(Palette.separator)

            SettingToggle(
                title: "Show Dock icon",
                subtitle: "Easier to find than the menu bar icon alone",
                isOn: Binding(
                    get: { settings.showDockIcon },
                    set: { settings.showDockIcon = $0 }
                )
            )
        }
    }

    // MARK: - While locked

    private var lockExperienceSection: some View {
        SectionCard(title: "While locked", icon: "sparkles") {
            SettingToggle(
                title: "Full-screen overlay",
                subtitle: "Dim the screen and show a clear “locked” badge",
                isOn: Binding(
                    get: { settings.showLockOverlay },
                    set: { settings.showLockOverlay = $0 }
                )
            )

            Divider().overlay(Palette.separator)

            SettingToggle(
                title: "Sound & haptics",
                subtitle: "Play a cue when you lock or unlock",
                isOn: Binding(
                    get: { settings.feedbackEnabled },
                    set: { settings.feedbackEnabled = $0 }
                )
            )

            Divider().overlay(Palette.separator)

            SettingToggle(
                title: "Also lock trackpad",
                subtitle: "In Cleaning mode, block the pointer as well",
                isOn: Binding(
                    get: { settings.lockTrackpadWhileCleaning },
                    set: { settings.lockTrackpadWhileCleaning = $0 }
                ),
                tint: LockMode.cleaning.tint
            )
        }
    }

    // MARK: - Boss key

    private var bossSection: some View {
        SectionCard(title: "Panic hide", icon: "eye.slash") {
            SettingToggle(
                title: "Boss key",
                subtitle: "Hide every screen instantly — press again or Esc to reveal",
                isOn: Binding(
                    get: { settings.bossKeyEnabled },
                    set: { settings.bossKeyEnabled = $0 }
                )
            )

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Hidden screen")

                Picker("", selection: Binding(
                    get: { settings.bossScreenStyle },
                    set: { settings.bossScreenStyle = $0 }
                )) {
                    ForEach(BossStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(!settings.bossKeyEnabled)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Shortcut")

                shortcutField(
                    chord: settings.bossKeyShortcut,
                    isRecording: recording == .boss,
                    enabled: settings.bossKeyEnabled
                ) {
                    if recording == .boss { stopRecording() } else { startRecording(.boss) }
                }

                Text("Works anywhere, even in the background.")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkTertiary)

                if let bossError {
                    Text(bossError)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.danger)
                }

                Button("Reset to default") {
                    settings.bossKeyShortcut = .bossDefault
                    bossError = nil
                    stopRecording()
                }
                .buttonStyle(LinkButtonStyle())
                .foregroundStyle(Palette.accent)
            }
        }
    }

    // MARK: - Emergency unlock

    private var emergencySection: some View {
        SectionCard(title: "Emergency unlock", icon: "keyboard") {
            SettingToggle(
                title: "Enable shortcut",
                subtitle: "Unlock instantly while the keyboard is locked",
                isOn: Binding(
                    get: { settings.emergencyUnlockEnabled },
                    set: { settings.emergencyUnlockEnabled = $0 }
                )
            )
            .disabled(state.isLocked)

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Shortcut")

                shortcutField(
                    chord: settings.emergencyShortcut,
                    isRecording: recording == .emergency,
                    enabled: settings.emergencyUnlockEnabled && !state.isLocked
                ) {
                    if recording == .emergency { stopRecording() } else { startRecording(.emergency) }
                }

                Text("Include at least one modifier (⌃ ⌥ ⇧ ⌘).")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkTertiary)

                if let shortcutError {
                    Text(shortcutError)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.danger)
                }

                Button("Reset to default") {
                    settings.resetEmergencyShortcut()
                    shortcutError = nil
                    stopRecording()
                }
                .buttonStyle(LinkButtonStyle())
                .foregroundStyle(Palette.accent)
                .disabled(state.isLocked)
            }
        }
    }

    // MARK: - Permissions

    private var accessibilitySection: some View {
        SectionCard(title: "Permissions", icon: "hand.raised.fill") {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Accessibility")
                        .font(Typo.bodyMedium)
                        .foregroundStyle(Palette.ink)
                    Text(state.isTrusted ? "Granted" : "Required to lock the keyboard")
                        .font(Typo.footnote)
                        .foregroundStyle(state.isTrusted ? Palette.accent : Palette.inkSecondary)
                }

                Spacer()

                Button("Open") { state.openAccessibilitySettings() }
                    .font(Typo.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    // MARK: - Pieces

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(Typo.footnote)
            .foregroundStyle(Palette.inkSecondary)
    }

    private func shortcutField(
        chord: KeyChord,
        isRecording: Bool,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(isRecording ? "Press new shortcut…" : chord.spacedDisplayString)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(isRecording ? Palette.accent : Palette.ink)
                    .contentTransition(.opacity)

                Spacer()

                Image(systemName: isRecording ? "record.circle" : "pencil")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isRecording ? Palette.danger : Palette.inkSecondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .fill(Palette.fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .strokeBorder(
                        isRecording ? Palette.accent.opacity(0.6) : Palette.separator,
                        lineWidth: isRecording ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
    }

    // MARK: - Recording

    private func startRecording(_ target: Recorder) {
        shortcutError = nil
        bossError = nil
        recording = target
        removeMonitor()

        recorderMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                DispatchQueue.main.async { stopRecording() }
                return nil
            }

            guard let chord = KeyChord.from(event: event) else {
                DispatchQueue.main.async {
                    let message = "Add a modifier key, then press a letter or number."
                    switch target {
                    case .emergency: shortcutError = message
                    case .boss: bossError = message
                    }
                }
                return nil
            }

            DispatchQueue.main.async {
                switch target {
                case .emergency:
                    settings.emergencyShortcut = chord
                    shortcutError = nil
                case .boss:
                    settings.bossKeyShortcut = chord
                    bossError = nil
                }
                stopRecording()
            }
            return nil
        }
    }

    private func stopRecording() {
        recording = nil
        removeMonitor()
    }

    private func removeMonitor() {
        if let recorderMonitor {
            NSEvent.removeMonitor(recorderMonitor)
            self.recorderMonitor = nil
        }
    }
}
