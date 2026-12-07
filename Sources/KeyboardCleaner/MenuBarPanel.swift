import AppKit
import SwiftUI

/// The menu bar popover: choose a mode and lock, or watch a running session.
struct MenuBarPanel: View {
    @Bindable var state: AppState
    @State private var route: PanelRoute = .home
    @State private var selectedMode: LockMode = .cleaning
    @Environment(\.dismiss) private var dismiss
    @State private var panelWindow = PanelWindowReference()

    private final class PanelWindowReference {
        weak var window: NSWindow?
    }

    private struct PanelWindowReader: NSViewRepresentable {
        let reference: PanelWindowReference

        final class Reader: NSView {
            weak var reference: PanelWindowReference?

            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                reference?.window = window
            }
        }

        func makeNSView(context: Context) -> Reader {
            let reader = Reader()
            reader.reference = reference
            return reader
        }

        func updateNSView(_ reader: Reader, context: Context) {
            reader.reference = reference
            reference.window = reader.window
        }
    }

    private enum PanelRoute: Equatable {
        case home
        case settings
    }

    var body: some View {
        Group {
            switch route {
            case .home:
                homePanel
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            case .settings:
                SettingsView(state: state) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        route = .home
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
            }
        }
        .background(PanelWindowReader(reference: panelWindow))
        .animation(.spring(response: 0.35, dampingFraction: 0.88), value: route)
        .onAppear {
            state.refreshTrust()
            state.settings.refreshLaunchAtLoginStatus()
            state.syncBlockerSettings()
        }
        .onChange(of: state.settings.emergencyShortcut) { _, _ in
            state.syncBlockerSettings()
        }
        .onChange(of: state.settings.emergencyUnlockEnabled) { _, _ in
            state.syncBlockerSettings()
        }
    }

    private var homePanel: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, 14)
                .padding(.bottom, 12)

            Divider().overlay(Palette.separator)

            Group {
                if !state.isTrusted {
                    permissionContent
                } else if state.isLocked {
                    lockedContent
                } else {
                    idleContent
                }
            }
            .padding(Metrics.gutter)
            .animation(.spring(response: 0.4, dampingFraction: 0.88), value: state.isLocked)
            .animation(.easeInOut(duration: 0.25), value: state.isTrusted)

            Divider().overlay(Palette.separator)

            footer
                .padding(.horizontal, Metrics.gutter)
                .padding(.vertical, 9)
        }
        .frame(width: Metrics.panelWidth)
        .background(PanelBackground())
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(statusColor.opacity(0.15))
                    .frame(width: 34, height: 34)

                Image(systemName: state.isLocked ? state.activeMode.icon : "keyboard.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(statusColor)
                    .contentTransition(.symbolEffect(.replace))
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("KeyboardCleaner")
                    .font(Typo.title)
                    .foregroundStyle(Palette.ink)

                Text(statusCaption)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
            }

            Spacer(minLength: 0)

            StatusPill(text: pillText, color: statusColor)
        }
    }

    private var statusCaption: String {
        if !state.isTrusted { return "Permission needed" }
        return state.isLocked ? "\(state.activeMode.shortTitle) session" : "Ready when you are"
    }

    private var statusColor: Color {
        if !state.isTrusted { return Palette.warn }
        return state.isLocked ? state.activeMode.tint : Palette.accent
    }

    private var pillText: String {
        if !state.isTrusted { return "SETUP" }
        return state.isLocked ? "LOCKED" : "READY"
    }

    // MARK: - Permission

    private var permissionContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Allow Accessibility access")
                .font(Typo.heading)
                .foregroundStyle(Palette.ink)

            Text("macOS only lets trusted apps block keyboard input. Grant access to get started.")
                .font(Typo.body)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(2)

            VStack(spacing: 8) {
                Button {
                    state.requestPermission()
                } label: {
                    Label("Request Access", systemImage: "hand.raised.fill")
                }
                .buttonStyle(FilledButtonStyle())

                Button {
                    state.openAccessibilitySettings()
                } label: {
                    Label("Open System Settings", systemImage: "gearshape")
                }
                .buttonStyle(QuietButtonStyle())
            }

            Divider().overlay(Palette.separator)

            VStack(alignment: .leading, spacing: 8) {
                Text("Already allowed it?")
                    .font(Typo.bodyMedium)
                    .foregroundStyle(Palette.ink)

                Text("macOS only applies the permission to a freshly launched app, so KeyboardCleaner needs to restart.")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    state.restartApp()
                } label: {
                    Label("Restart KeyboardCleaner", systemImage: "arrow.clockwise")
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
    }

    // MARK: - Idle (mode picker)

    private var idleContent: some View {
        VStack(spacing: 12) {
            modeGrid

            if selectedMode == .cleaning {
                trackpadToggle
            }

            Button {
                let window = panelWindow.window
                let didLock = withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    state.lock(mode: selectedMode)
                }
                // Keep errors visible, but never leave the controls over a video.
                if didLock && selectedMode != .cleaning {
                    dismiss()
                    if window?.isVisible == true {
                        window?.orderOut(nil)
                    }
                }
            } label: {
                Label("Start \(selectedMode.shortTitle)", systemImage: "lock.fill")
            }
            .buttonStyle(FilledButtonStyle(tint: selectedMode.tint))

            HintRow(
                icon: willBlockPointer ? "cursorarrow.slash" : "cursorarrow.click",
                text: pickerHintText
            )

            errorFooter
        }
    }

    /// Errors are actionable: a failed start almost always means the
    /// Accessibility grant needs a relaunch, so offer that inline.
    @ViewBuilder
    private var errorFooter: some View {
        if let error = state.lockError {
            VStack(alignment: .leading, spacing: 8) {
                Text(error)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.danger)
                    .fixedSize(horizontal: false, vertical: true)

                if state.needsRestart {
                    Button {
                        state.restartApp()
                    } label: {
                        Label("Restart KeyboardCleaner", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(QuietButtonStyle())
                }
            }
        }
    }

    private var modeGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
            spacing: 8
        ) {
            ForEach(LockMode.allCases) { mode in
                modeCard(mode)
            }
        }
    }

    private func modeCard(_ mode: LockMode) -> some View {
        let isSelected = selectedMode == mode
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
                selectedMode = mode
            }
        } label: {
            VStack(spacing: 7) {
                Image(systemName: mode.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isSelected ? mode.tint : Palette.inkSecondary)

                Text(mode.shortTitle)
                    .font(Typo.caption)
                    .foregroundStyle(isSelected ? Palette.ink : Palette.inkSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(isSelected ? mode.tint.opacity(0.12) : Palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .strokeBorder(
                        isSelected ? mode.tint.opacity(0.55) : Palette.separator,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mode.shortTitle). \(mode.pickerHint)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var trackpadToggle: some View {
        Toggle(isOn: Binding(
            get: { state.settings.lockTrackpadWhileCleaning },
            set: { state.settings.lockTrackpadWhileCleaning = $0 }
        )) {
            HStack(spacing: 8) {
                Image(systemName: "cursorarrow.slash")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.inkSecondary)
                    .frame(width: 16)
                Text("Also lock trackpad")
                    .font(Typo.caption)
                    .foregroundStyle(Palette.ink)

                Spacer(minLength: 0)
            }
        }
        .toggleStyle(.switch)
        .tint(LockMode.cleaning.tint)
        .controlSize(.small)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .strokeBorder(Palette.separator, lineWidth: 1)
        )
    }

    private var willBlockPointer: Bool {
        selectedMode.blocksPointer
            || (selectedMode == .cleaning && state.settings.lockTrackpadWhileCleaning)
    }

    private var pickerHintText: String {
        if selectedMode == .cleaning, state.settings.lockTrackpadWhileCleaning {
            return "Keyboard + trackpad locked · unlock with shortcut"
        }
        return selectedMode.pickerHint
    }

    // MARK: - Locked

    private var lockedContent: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                lockGlyph

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.formattedElapsed)
                        .font(Typo.metric)
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText())

                    Text("\(state.activeMode.title) · running")
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                }

                Spacer(minLength: 0)
            }

            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    state.unlock()
                }
            } label: {
                Label("Unlock", systemImage: "lock.open.fill")
            }
            .buttonStyle(FilledButtonStyle(tint: state.activeMode.tint))

            lockedHint

            errorFooter
        }
    }

    @ViewBuilder
    private var lockedHint: some View {
        if state.settings.emergencyUnlockEnabled || state.activePointerBlocked {
            HintRow(
                icon: "exclamationmark.keyboard",
                text: "Emergency unlock  \(state.settings.emergencyShortcut.spacedDisplayString)"
            )
        } else {
            HintRow(icon: "exclamationmark.triangle", text: "Emergency unlock is off")
        }
    }

    private var lockGlyph: some View {
        ZStack {
            Circle()
                .fill(state.activeMode.tint.opacity(0.12))
                .frame(width: 54, height: 54)

            Circle()
                .strokeBorder(state.activeMode.tint.opacity(0.4), lineWidth: 2)
                .frame(width: 54, height: 54)

            Image(systemName: state.activeMode.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(state.activeMode.tint)
                .symbolEffect(.pulse, options: .repeating, isActive: state.isLocked)
        }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.88)) {
                        route = .settings
                    }
                } label: {
                    Label("Settings", systemImage: "gearshape")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(LinkButtonStyle())

                appearanceToggle

                Spacer()

                Button("Quit") {
                    if state.isLocked { state.unlock() }
                    NSApp.terminate(nil)
                }
                .buttonStyle(LinkButtonStyle(destructive: true))
            }

            if let error = state.appearanceError {
                Text(error)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.warn)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Flips macOS between light and dark without leaving the panel.
    private var appearanceToggle: some View {
        Button {
            state.toggleSystemAppearance()
        } label: {
            Label(
                state.systemIsDark ? "Light" : "Dark",
                systemImage: state.systemIsDark ? "sun.max.fill" : "moon.fill"
            )
            .labelStyle(.titleAndIcon)
            .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(LinkButtonStyle())
        .help("Switch macOS between light and dark appearance")
        .accessibilityLabel(state.systemIsDark ? "Switch to light appearance" : "Switch to dark appearance")
    }
}
