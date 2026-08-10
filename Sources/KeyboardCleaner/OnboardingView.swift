import AppKit
import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void

    @State private var settings = AppSettings()
    @State private var page = 0
    @State private var appeared = false

    private let pages: [OnboardingPage] = [
        .init(
            symbol: "keyboard.fill",
            title: "Clean your keyboard\nwithout the chaos",
            body: "KeyboardCleaner blocks accidental key presses while you wipe your Mac. Keys stay silent until you’re done."
        ),
        .init(
            symbol: "menubar.arrow.up.rectangle",
            title: "Always within\nreach",
            body: "The app lives in the menu bar. Click the icon, lock, clean, unlock — and it stays out of your Dock."
        ),
        .init(
            symbol: "lock.shield.fill",
            title: "Safe and\nin control",
            body: "Your mouse keeps working, and an emergency shortcut always unlocks. Accessibility permission is required on first use."
        ),
        .init(
            symbol: "square.grid.2x2.fill",
            title: "One lock,\nmany moments",
            body: "Pick a mode for how you’re using your Mac — the keyboard locks to match."
        ),
        .init(
            symbol: "power.circle.fill",
            title: "Start with\nyour Mac",
            body: "Turn on Launch at login so KeyboardCleaner is ready in the menu bar every time you sign in."
        )
    ]

    private var isLastPage: Bool { page == pages.count - 1 }
    private var modesPageIndex: Int { pages.count - 2 }

    var body: some View {
        ZStack {
            OnboardingBackground(page: page)

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 28)
                    .padding(.top, 22)

                Group {
                    if isLastPage {
                        launchAtLoginPage
                    } else if page == modesPageIndex {
                        modesPage
                    } else {
                        pageContent(pages[page], index: page)
                    }
                }
                .id(page)
                .transition(
                    .asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    )
                )

                bottomBar
                    .padding(.horizontal, 28)
                    .padding(.bottom, 26)
                    .padding(.top, 8)
            }
        }
        .frame(width: 460, height: 620)
        .onAppear {
            settings.refreshLaunchAtLoginStatus()
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
        }
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 10) {
                AppIconView()
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: .black.opacity(0.14), radius: 7, y: 2)

                Text("KeyboardCleaner")
                    .font(Typo.title)
                    .foregroundStyle(Palette.ink)
            }

            Spacer()

            if !isLastPage {
                Button("Skip") { onFinish() }
                    .buttonStyle(LinkButtonStyle())
            }
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : -8)
    }

    private func pageContent(_ item: OnboardingPage, index: Int) -> some View {
        VStack(spacing: 22) {
            Spacer(minLength: 12)

            ZStack {
                Circle()
                    .fill(Palette.accent.opacity(0.12))
                    .frame(width: 128, height: 128)

                if index == 0, let nsImage = NSImage.appIcon {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 104, height: 104)
                        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                        .shadow(color: Palette.accent.opacity(0.3), radius: 22, y: 10)
                } else {
                    Image(systemName: item.symbol)
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(index == 2 ? LockMode.cleaning.tint : Palette.accent)
                        .symbolEffect(.bounce, value: page)
                }
            }
            .opacity(appeared ? 1 : 0)

            headline(item)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 36)
    }

    private var modesPage: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 4)

            headline(pages[page])

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                spacing: 12
            ) {
                ForEach(LockMode.allCases) { mode in
                    VStack(spacing: 7) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 21, weight: .semibold))
                            .foregroundStyle(mode.tint)
                            .frame(height: 26)

                        Text(mode.shortTitle)
                            .font(Typo.bodyMedium)
                            .foregroundStyle(Palette.ink)

                        Text(mode.pickerHint)
                            .font(.system(size: 10.5, weight: .regular, design: .rounded))
                            .foregroundStyle(Palette.inkSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Palette.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(mode.tint.opacity(0.25), lineWidth: 1)
                    )
                }
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 36)
        .opacity(appeared ? 1 : 0)
    }

    private var launchAtLoginPage: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)

            ZStack {
                Circle()
                    .fill(Palette.accent.opacity(0.12))
                    .frame(width: 112, height: 112)

                Image(systemName: "power.circle.fill")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .symbolEffect(.bounce, value: page)
            }

            headline(pages[page])

            SettingToggle(
                title: "Launch at login",
                subtitle: "Open automatically when you sign in to your Mac",
                isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.launchAtLogin = $0 }
                )
            )
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(Palette.separator, lineWidth: 1)
            )
            .padding(.horizontal, 8)

            if let error = settings.launchAtLoginError {
                Text(error)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.warn)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 36)
        .opacity(appeared ? 1 : 0)
    }

    private func headline(_ item: OnboardingPage) -> some View {
        VStack(spacing: 11) {
            Text(item.title)
                .font(.system(size: 29, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .tracking(-0.4)

            Text(item.body)
                .font(.system(size: 14, weight: .regular, design: .rounded))
                .foregroundStyle(Palette.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .frame(maxWidth: 340)
                .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 12)
    }

    private var bottomBar: some View {
        VStack(spacing: 16) {
            HStack(spacing: 7) {
                ForEach(0..<pages.count, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? Palette.accent : Palette.inkSecondary.opacity(0.28))
                        .frame(width: index == page ? 20 : 6, height: 6)
                        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
                }
            }

            Button {
                if !isLastPage {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { page += 1 }
                } else {
                    onFinish()
                }
            } label: {
                Text(isLastPage ? "Go to Menu Bar" : "Continue")
                    .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                    .padding(.vertical, 3)
            }
            .buttonStyle(FilledButtonStyle())

            Text(isLastPage ? "Look for the icon in the top-right menu bar" : " ")
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
        }
        .opacity(appeared ? 1 : 0)
    }
}

// MARK: - Models & chrome

private struct OnboardingPage {
    let symbol: String
    let title: String
    let body: String
}

private struct AppIconView: View {
    var body: some View {
        if let image = NSImage.appIcon {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Palette.accent.opacity(0.2))
                .overlay {
                    Image(systemName: "keyboard.fill")
                        .foregroundStyle(Palette.accent)
                }
        }
    }
}

/// Soft, appearance-aware backdrop. Kept low-contrast so content stays crisp.
private struct OnboardingBackground: View {
    let page: Int

    var body: some View {
        ZStack {
            Palette.surface

            // Radial gradients rather than blurred shapes: they render
            // identically everywhere, including offscreen snapshots.
            glow(Palette.accent.opacity(0.20), size: 420)
                .offset(x: page % 2 == 0 ? -110 : 60, y: -190)
                .animation(.easeInOut(duration: 0.6), value: page)

            glow(LockMode.cleaning.tint.opacity(0.16), size: 360)
                .offset(x: page == 2 ? -40 : 130, y: 210)
                .animation(.easeInOut(duration: 0.6), value: page)
        }
        .ignoresSafeArea()
    }

    private func glow(_ color: Color, size: CGFloat) -> some View {
        RadialGradient(
            colors: [color, color.opacity(0)],
            center: .center,
            startRadius: 0,
            endRadius: size / 2
        )
        .frame(width: size, height: size)
    }
}

extension NSImage {
    static var appIcon: NSImage? {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
            ?? Bundle.main.url(forResource: "AppIcon", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        return NSImage(named: NSImage.applicationIconName)
    }
}
