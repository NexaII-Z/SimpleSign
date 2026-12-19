import SwiftUI

struct LauncherView: View {
    @EnvironmentObject private var session: Session
    @AppStorage("wallpaper") private var wallpaper = Wallpaper.aurora.rawValue
    @State private var showSettings = false
    @State private var showAbout = false

    var body: some View {
        ZStack {
            WallpaperView(name: wallpaper).ignoresSafeArea()
            Color.black.opacity(0.25).ignoresSafeArea()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 56) { menu; computer }.padding(48)
                VStack(spacing: 32) { computer; menu }.padding(28)
            }
        }
        .foregroundStyle(.white)
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsForm()
                    .navigationTitle("Settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showSettings = false } } }
            }
        }
        .sheet(isPresented: $showAbout) { AboutSheet() }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Welcome!").font(.system(size: 46, weight: .bold, design: .rounded))
            Text("Your iPad, dressed as a Mac.").foregroundStyle(.white.opacity(0.8)).padding(.bottom, 8)
            LauncherButton(title: "Launch MacVibe", icon: "play.fill", prominent: true) { session.launch() }
            LauncherButton(title: "Settings", icon: "gearshape.fill") { showSettings = true }
            LauncherButton(title: "What Is MacVibe", icon: "questionmark.circle.fill") { showAbout = true }
        }
        .frame(maxWidth: 380, alignment: .leading)
    }

    private var computer: some View {
        VStack(spacing: 20) {
            Image(systemName: "laptopcomputer")
                .font(.system(size: 120, weight: .regular))
                .padding(44)
                .vibeGlass(in: RoundedRectangle(cornerRadius: 56, style: .continuous))
            HStack(spacing: 8) {
                Circle().fill(Color.red).frame(width: 9, height: 9)
                Text("MacVibe Is Not Launched").font(.system(size: 15, weight: .medium))
            }
        }
    }
}

struct LauncherButton: View {
    let title: String
    let icon: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 26)
                Text(title).fontWeight(.semibold)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .foregroundStyle(.white)
            .background(prominent ? Color.blue.opacity(0.55) : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .vibeGlass(in: Capsule(), interactive: true)
    }
}

struct BootView: View {
    @EnvironmentObject private var session: Session
    @State private var progress = 0.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 36) {
                Image(systemName: "applelogo").font(.system(size: 72)).foregroundStyle(.white)
                ProgressView(value: progress)
                    .tint(.white)
                    .frame(width: 190)
            }
        }
        .task {
            for i in 1...20 {
                try? await Task.sleep(nanoseconds: 80_000_000)
                progress = Double(i) / 20
            }
            session.phase = .desktop
        }
    }
}

struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: "laptopcomputer").font(.system(size: 54)).foregroundStyle(.blue)
                    Text("MacVibe").font(.largeTitle.bold())
                    Text("A macOS-style desktop that lives inside one iOS app. It is not macOS and cannot run Mac apps. It gives you the look and workflow: windows, a dock, a menu bar, Liquid Glass, and a handful of built-in apps.")
                    Text("Built in").font(.headline).padding(.top, 6)
                    Text("• Finder, Browser, TextEdit, Preview, Calculator and System Settings\n• Draggable, resizable windows with minimize and zoom\n• A pointer that follows your finger or a Bluetooth mouse\n• Downloads from the Browser saved to Files/Downloads")
                    Text("Your files").font(.headline).padding(.top, 6)
                    Text("Everything lives in the iOS Files app under On My iPad > MacVibe > Files. Add files there and they appear in Finder.")
                    Text("Limits").font(.headline).padding(.top, 6)
                    Text("Windows are inside the app, so iOS can pause them in the background. Google sign-in can refuse embedded browsers.")
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
