import SwiftUI

struct InstallSheet: View {
    let build: SignedBuild

    @StateObject private var installer: OTAInstaller
    @Environment(\.dismiss) private var dismiss

    init(build: SignedBuild) {
        self.build = build
        _installer = StateObject(wrappedValue: OTAInstaller(build: build))
    }

    private var message: String {
        switch installer.phase {
        case .preparing: return "Starting the install server…"
        case .awaitingPrompt: return "Tap Install on the iOS prompt, then go to your Home Screen."
        case .manifestServed: return "Preparing the install…"
        case .transferring: return "Sending the app to iOS…"
        case .delivered: return "Sent. The app is installing on your Home Screen."
        case .failed(let reason): return reason
        }
    }

    private var failed: Bool {
        if case .failed = installer.phase { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            ArtworkView(file: build.artwork, side: 88)
            Text(build.title).font(.title2.bold())
            Text(build.bundleID).font(.footnote).foregroundStyle(.secondary)

            if installer.phase == .delivered {
                Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundStyle(.green)
            } else if failed {
                Image(systemName: "exclamationmark.triangle.fill").font(.largeTitle).foregroundStyle(.orange)
            } else {
                ProgressView()
            }

            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(failed ? .red : .secondary)
                .padding(.horizontal, 32)
            Spacer()

            Button { dismiss() } label: {
                Text(installer.phase == .delivered ? "Done" : "Close").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
        }
        .onAppear { installer.begin() }
        .onDisappear { installer.shutdown() }
    }
}
