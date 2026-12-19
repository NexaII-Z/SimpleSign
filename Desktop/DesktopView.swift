import SwiftUI

struct DesktopView: View {
    @StateObject private var wm = WindowManager()
    @Environment(CursorState.self) private var cursor
    @AppStorage("wallpaper") private var wallpaper = Wallpaper.aurora.rawValue
    @State private var didOpenFirst = false

    var body: some View {
        ZStack {
            WallpaperView(name: wallpaper).ignoresSafeArea()
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Color.clear
                    ForEach(wm.windows) { w in
                        if !w.minimized {
                            WindowView(id: w.id).zIndex(Double(w.z))
                        }
                    }
                    VStack(spacing: 0) {
                        MenuBarView()
                        Spacer(minLength: 0)
                        DockView().padding(.bottom, 8)
                    }
                    .zIndex(100_000)
                    CursorOverlay().zIndex(200_000)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .onAppear {
                    wm.setDesktop(geo.size)
                    if !didOpenFirst {
                        didOpenFirst = true
                        wm.open(.finder)
                    }
                }
                .onChange(of: geo.size) { _, new in wm.setDesktop(new) }
                .onContinuousHover { phase in
                    if case .active(let p) = phase { cursor.hover(p) }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0).onChanged { cursor.touch($0.location) }
                )
            }
        }
        .environmentObject(wm)
    }
}

struct WindowView: View {
    let id: UUID
    @EnvironmentObject private var wm: WindowManager
    @State private var dragOrigin: CGPoint?
    @State private var resizeBase: CGSize?

    var body: some View {
        if let w = wm.window(id) {
            let front = wm.frontmost?.id == id
            VStack(spacing: 0) {
                titleBar(w, front: front)
                Divider()
                AppContent(kind: w.kind, url: w.url, opener: { [wm] kind, url in wm.open(kind, url: url) })
                    .equatable()
            }
            .frame(width: w.frame.width, height: w.frame.height)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(front ? 0.28 : 0.12), lineWidth: 0.8)
            )
            .overlay(alignment: .bottomTrailing) { resizeHandle(w) }
            .shadow(color: .black.opacity(front ? 0.45 : 0.2), radius: front ? 28 : 12, y: 10)
            .position(x: w.frame.midX, y: w.frame.midY)
            .simultaneousGesture(TapGesture().onEnded { wm.focus(id) })
        }
    }

    private func titleBar(_ w: WindowState, front: Bool) -> some View {
        HStack(spacing: 6) {
            light(.red, "xmark", front) { wm.close(id) }
            light(.yellow, "minus", front) { wm.minimize(id) }
            light(.green, "arrow.up.left.and.arrow.down.right", front) { wm.toggleMaximize(id) }
            Spacer()
            Text(w.title)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(front ? Color.primary : Color.secondary)
            Spacer()
            Color.clear.frame(width: 70, height: 1)
        }
        .padding(.horizontal, 10)
        .frame(height: 38)
        .background(.regularMaterial)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { v in
                    if dragOrigin == nil {
                        dragOrigin = w.frame.origin
                        wm.focus(id)
                    }
                    if let o = dragOrigin {
                        wm.move(id, to: CGPoint(x: o.x + v.translation.width, y: o.y + v.translation.height))
                    }
                }
                .onEnded { _ in dragOrigin = nil }
        )
        .simultaneousGesture(TapGesture(count: 2).onEnded { wm.toggleMaximize(id) })
    }

    private func light(_ color: Color, _ symbol: String, _ front: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(front ? color : Color.gray.opacity(0.45)).frame(width: 13, height: 13)
                Image(systemName: symbol)
                    .font(.system(size: 6.5, weight: .heavy))
                    .foregroundStyle(Color.black.opacity(front ? 0.55 : 0))
            }
            .frame(width: 26, height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func resizeHandle(_ w: WindowState) -> some View {
        Image(systemName: "line.diagonal")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Color.secondary.opacity(0.7))
            .frame(width: 32, height: 32)
            .background(Color.white.opacity(0.001))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { v in
                        if resizeBase == nil {
                            resizeBase = w.frame.size
                            wm.focus(id)
                        }
                        if let b = resizeBase {
                            wm.resize(id, to: CGSize(width: b.width + v.translation.width,
                                                     height: b.height + v.translation.height))
                        }
                    }
                    .onEnded { _ in resizeBase = nil }
            )
    }
}

struct AppContent: View, Equatable {
    let kind: AppKind
    let url: URL?
    let opener: Opener

    static func == (a: AppContent, b: AppContent) -> Bool { a.kind == b.kind && a.url == b.url }

    var body: some View {
        switch kind {
        case .finder: FinderView(startURL: url, opener: opener)
        case .browser: BrowserView(opener: opener)
        case .textEdit: TextEditView(url: url)
        case .preview: PreviewView(url: url)
        case .calculator: CalculatorView()
        case .settings: SettingsForm()
        }
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var wm: WindowManager
    @EnvironmentObject private var session: Session
    @State private var showAbout = false

    var body: some View {
        HStack(spacing: 2) {
            Menu {
                Button("About MacVibe") { showAbout = true }
                Divider()
                Button("System Settings…") { wm.launch(.settings) }
                Divider()
                Button("Quit MacVibe", role: .destructive) { session.quit() }
            } label: {
                Image(systemName: "applelogo").font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 8).frame(height: 26).foregroundStyle(.primary)
            }
            Text(wm.frontmost?.kind.title ?? "Finder")
                .font(.system(size: 13, weight: .bold)).padding(.horizontal, 6)

            Menu {
                Button("New Finder Window") { wm.open(.finder) }
                Button("New Browser Window") { wm.open(.browser) }
                Button("New Text Document") { wm.open(.textEdit) }
                Divider()
                Button("Close Window") { if let f = wm.frontmost { wm.close(f.id) } }
            } label: { title("File") }

            Menu {
                Button("Cut") { send(#selector(UIResponderStandardEditActions.cut(_:))) }
                Button("Copy") { send(#selector(UIResponderStandardEditActions.copy(_:))) }
                Button("Paste") { send(#selector(UIResponderStandardEditActions.paste(_:))) }
                Button("Select All") { send(#selector(UIResponderStandardEditActions.selectAll(_:))) }
            } label: { title("Edit") }

            Menu {
                Button("Enter / Exit Full Screen") { if let f = wm.frontmost { wm.toggleMaximize(f.id) } }
            } label: { title("View") }

            Menu {
                Button("Minimize") { if let f = wm.frontmost { wm.minimize(f.id) } }
                Button("Zoom") { if let f = wm.frontmost { wm.toggleMaximize(f.id) } }
                Divider()
                Button("Minimize All") { wm.minimizeAll() }
                Button("Close All Windows", role: .destructive) { wm.closeAll() }
                if !wm.windows.isEmpty { Divider() }
                ForEach(wm.windows) { w in
                    Button(w.title) { wm.restore(w.id) }
                }
            } label: { title("Window") }

            Menu {
                Button("About MacVibe") { showAbout = true }
            } label: { title("Help") }

            Spacer(minLength: 8)

            HStack(spacing: 12) {
                BatteryStatus()
                Image(systemName: "wifi").font(.system(size: 13, weight: .semibold))
                TimelineView(.periodic(from: .now, by: 20)) { ctx in
                    Text(ctx.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
                        .font(.system(size: 13, weight: .medium))
                }
            }
            .padding(.trailing, 10)
        }
        .frame(height: WindowManager.menuBarHeight)
        .vibeGlass(in: Rectangle())
        .sheet(isPresented: $showAbout) { AboutSheet() }
    }

    private func title(_ s: String) -> some View {
        Text(s).font(.system(size: 13)).foregroundStyle(.primary).padding(.horizontal, 7).frame(height: 26)
    }

    private func send(_ sel: Selector) {
        UIApplication.shared.sendAction(sel, to: nil, from: nil, for: nil)
    }
}

struct BatteryStatus: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            let level = UIDevice.current.batteryLevel
            let charging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full
            HStack(spacing: 4) {
                if level >= 0 { Text("\(Int(level * 100))%").font(.system(size: 12, weight: .medium)) }
                Image(systemName: symbol(level, charging)).font(.system(size: 14))
            }
        }
        .onAppear { UIDevice.current.isBatteryMonitoringEnabled = true }
    }

    private func symbol(_ l: Float, _ charging: Bool) -> String {
        if charging { return "battery.100percent.bolt" }
        if l < 0 || l > 0.75 { return "battery.100percent" }
        if l > 0.5 { return "battery.75percent" }
        if l > 0.25 { return "battery.50percent" }
        if l > 0.1 { return "battery.25percent" }
        return "battery.0percent"
    }
}

struct DockView: View {
    @EnvironmentObject private var wm: WindowManager
    @AppStorage("dockSize") private var dockSize = 54.0

    var body: some View {
        let count = CGFloat(AppKind.allCases.count)
        let size = max(34, min(CGFloat(dockSize), (wm.desktopSize.width - 70) / count - 12))
        HStack(spacing: 10) {
            ForEach(AppKind.allCases) { kind in
                DockIcon(kind: kind, size: size)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .vibeGlass(in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

struct DockIcon: View {
    @EnvironmentObject private var wm: WindowManager
    let kind: AppKind
    let size: CGFloat
    @State private var hover = false

    var body: some View {
        let running = wm.windows.contains { $0.kind == kind }
        Button { wm.launch(kind) } label: {
            VStack(spacing: 3) {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                        .fill(LinearGradient(colors: kind.gradient, startPoint: .top, endPoint: .bottom))
                    Image(systemName: kind.symbol)
                        .font(.system(size: size * 0.5, weight: .semibold))
                        .foregroundStyle(kind == .textEdit ? Color.gray : Color.white)
                }
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                Circle().fill(running ? Color.primary.opacity(0.8) : Color.clear).frame(width: 4, height: 4)
            }
            .scaleEffect(hover ? 1.18 : 1, anchor: .bottom)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: hover)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .contextMenu {
            Button("New Window") { wm.open(kind) }
            if running { Button("Close All Windows", role: .destructive) { wm.closeAll(kind) } }
        }
    }
}
