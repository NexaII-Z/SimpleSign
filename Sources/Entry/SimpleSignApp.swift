import SwiftUI

@main
struct SimpleSignApp: App {
    @StateObject private var workspace = Workspace()

    var body: some Scene {
        WindowGroup {
            DashboardScreen()
                .environmentObject(workspace)
        }
    }
}
