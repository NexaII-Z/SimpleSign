import SwiftUI

@main
struct MacVibeApp: App {
    @StateObject private var session = Session()
    @State private var cursor = CursorState()

    init() { FileStore.bootstrap() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environment(cursor)
        }
    }
}

final class Session: ObservableObject {
    enum Phase { case launcher, booting, desktop }
    @Published var phase: Phase = .launcher
    func launch() { phase = .booting }
    func quit() { phase = .launcher }
}

struct RootView: View {
    @EnvironmentObject private var session: Session
    @AppStorage("dark") private var dark = true

    var body: some View {
        ZStack {
            switch session.phase {
            case .launcher: LauncherView().transition(.opacity)
            case .booting: BootView().transition(.opacity)
            case .desktop: DesktopView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: session.phase)
        .preferredColorScheme(dark ? .dark : .light)
        .statusBarHidden(true)
    }
}
