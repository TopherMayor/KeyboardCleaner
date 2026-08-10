import AppKit
import SwiftUI

// The single source of truth for colour, type and spacing. Everything here is
// appearance-aware, so views never branch on `colorScheme` themselves.

// MARK: - Colour

extension Color {
    init(lockHex hex: UInt32, opacity: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }

    /// Resolves per appearance, so a single token works in light and dark.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

enum Palette {
    /// Brand accent — the "ready / safe" colour.
    static let accent = Color(lockHex: 0x14887A)
    static let warn = Color(lockHex: 0xB8791F)
    static let danger = Color(lockHex: 0xC4473A)

    /// Primary text.
    static let ink = Color.adaptive(light: 0x14232B, dark: 0xEAF0F2)
    /// Supporting text — labels, descriptions.
    static let inkSecondary = Color.adaptive(light: 0x4A5A63, dark: 0xA3B1B8)
    /// De-emphasised text — hints, footnotes. Still readable.
    static let inkTertiary = Color.adaptive(light: 0x6C7B84, dark: 0x84939B)

    /// Window background behind the material.
    static let surface = Color.adaptive(light: 0xF5F8F8, dark: 0x141B20)
    /// Raised container (cards, wells).
    static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x1E262C)
    /// Subtle filled areas (hint rows, unselected chips).
    static let fill = Color.adaptive(light: 0xEDF1F2, dark: 0x232C33)
    /// Hairlines and borders.
    static let separator = Color.adaptive(light: 0xDCE3E5, dark: 0x2E383F)
}

// MARK: - Type

enum Typo {
    static let title = Font.system(size: 14, weight: .semibold, design: .rounded)
    static let heading = Font.system(size: 16, weight: .semibold, design: .rounded)
    static let body = Font.system(size: 12.5, weight: .regular, design: .rounded)
    static let bodyMedium = Font.system(size: 12.5, weight: .medium, design: .rounded)
    static let caption = Font.system(size: 11.5, weight: .medium, design: .rounded)
    static let footnote = Font.system(size: 11, weight: .regular, design: .rounded)
    static let button = Font.system(size: 13.5, weight: .semibold, design: .rounded)
    static let sectionLabel = Font.system(size: 10.5, weight: .bold, design: .rounded)
    static let pill = Font.system(size: 10, weight: .bold, design: .rounded)
    static let metric = Font.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit()
}

// MARK: - Metrics

enum Metrics {
    static let panelWidth: CGFloat = 320
    static let gutter: CGFloat = 16
    static let cardRadius: CGFloat = 12
    static let controlRadius: CGFloat = 10
}

// MARK: - Shared components

/// The panel/settings background: a native material with a whisper of accent
/// at the top edge. Deliberately flat behind content so nothing muddies it.
struct PanelBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            Palette.surface

            LinearGradient(
                colors: [Palette.accent.opacity(0.10), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
        }
        .ignoresSafeArea()
    }
}

/// Small uppercase status chip (READY / LOCKED / SETUP).
struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(Typo.pill)
            .tracking(0.7)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.14)))
            .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.5))
    }
}

/// A quiet informational row — icon plus one line of guidance.
struct HintRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.inkSecondary)
                .frame(width: 16)

            Text(text)
                .font(Typo.caption)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                .fill(Palette.fill)
        )
    }
}

/// Grouped settings container with a section label.
struct SectionCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(Typo.sectionLabel)
                .tracking(0.5)
                .textCase(.uppercase)
                .foregroundStyle(Palette.inkTertiary)
                .labelStyle(.titleAndIcon)

            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .strokeBorder(Palette.separator, lineWidth: 1)
        )
    }
}

/// Title + description + switch, the standard settings control.
struct SettingToggle: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    var tint: Color = Palette.accent

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Typo.bodyMedium)
                    .foregroundStyle(Palette.ink)
                Text(subtitle)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.switch)
        .tint(tint)
    }
}

// MARK: - Button styles

struct FilledButtonStyle: ButtonStyle {
    var tint: Color = Palette.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.button)
            .foregroundStyle(.white)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(tint)
                    .brightness(configuration.isPressed ? -0.05 : 0)
            )
            .shadow(color: tint.opacity(0.18), radius: 5, y: 2)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.button)
            .foregroundStyle(Palette.ink)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.fill)
                    .opacity(configuration.isPressed ? 0.7 : 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .strokeBorder(Palette.separator, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Text-only footer action.
struct LinkButtonStyle: ButtonStyle {
    var destructive = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.caption)
            .foregroundStyle(destructive ? Palette.danger : Palette.inkSecondary)
            .opacity(configuration.isPressed ? 0.5 : 1)
            .contentShape(Rectangle())
    }
}
