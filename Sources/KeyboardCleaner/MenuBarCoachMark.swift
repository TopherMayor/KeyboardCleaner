import AppKit
import SwiftUI

/// A one-off pointer to the menu bar icon, shown right after onboarding.
///
/// Menu bar apps are easy to lose — on notched MacBooks the icon can even be
/// pushed behind the camera housing. This floats a short-lived hint under the
/// top-right of the screen so the very first thing people see is where the app
/// actually lives. No notification permission involved.
@MainActor
final class MenuBarCoachMark {
    private static var window: NSWindow?

    static func show() {
        guard window == nil, let screen = NSScreen.main else { return }

        let size = NSSize(width: 268, height: 82)
        let frame = screen.frame
        let visible = screen.visibleFrame
        // Just below the menu bar, tucked against the right edge.
        let origin = NSPoint(
            x: min(frame.maxX - size.width - 12, visible.maxX - size.width - 12),
            y: visible.maxY - size.height - 6
        )

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: CoachMarkView { dismiss() })
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        window = panel
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.35
            panel.animator().alphaValue = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { dismiss() }
    }

    static func dismiss() {
        guard let panel = window else { return }
        window = nil
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.orderOut(nil)
        }
    }
}

private struct CoachMarkView: View {
    let onDismiss: () -> Void
    @State private var bob = false

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "arrow.up")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Palette.accent)
                .offset(y: bob ? -3 : 1)
                .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: bob)

            VStack(alignment: .leading, spacing: 2) {
                Text("KeyboardCleaner lives up here")
                    .font(Typo.bodyMedium)
                    .foregroundStyle(Palette.ink)

                Text("Click the ⌨️ icon in the menu bar to lock your keyboard.")
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.card)
                .shadow(color: .black.opacity(0.22), radius: 16, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Palette.separator, lineWidth: 1)
        )
        .padding(6)
        .contentShape(Rectangle())
        .onTapGesture { onDismiss() }
        .onAppear { bob = true }
    }
}
