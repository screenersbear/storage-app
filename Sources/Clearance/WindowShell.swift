import SwiftUI

/// What the window shows in each form (docs/DESIGN.md, "Windowed mode"): the app inside its own frame, the small
/// badge, or in full screen the app alone with no frame. The model is the same in all three, so switching never
/// loses the folder or tab on screen.
struct WindowShell: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var window = WindowSwitch.shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            switch window.form {
            case .full: MainView()
            case .normal: WindowFrame { MainView() }
            case .small: SmallBadge()
            }
        }
        .ignoresSafeArea()             // the hidden Mac title bar leaves no gap above the frame
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
        .background(WindowAccessor())
        .onAppear { OpenWindowBridge.open = { openWindow(id: "main") } }
        .transaction { if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { $0.animation = nil } }
    }
}
