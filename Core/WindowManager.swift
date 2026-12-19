import SwiftUI

typealias Opener = (AppKind, URL?) -> Void

struct WindowState: Identifiable {
    let id = UUID()
    var kind: AppKind
    var url: URL?
    var frame: CGRect
    var minimized = false
    var maximized = false
    var restoreFrame: CGRect?
    var z: Int
    var title: String { url?.lastPathComponent ?? kind.title }
}

final class WindowManager: ObservableObject {
    static let menuBarHeight: CGFloat = 30
    static let dockReserve: CGFloat = 96

    @Published var windows: [WindowState] = []
    @Published var desktopSize = CGSize(width: 1000, height: 700)
    private var zCounter = 0

    func window(_ id: UUID) -> WindowState? { windows.first { $0.id == id } }
    var frontmost: WindowState? { windows.filter { !$0.minimized }.max { $0.z < $1.z } }
    private func index(_ id: UUID) -> Int? { windows.firstIndex { $0.id == id } }

    func setDesktop(_ size: CGSize) {
        guard size != desktopSize, size.width > 0 else { return }
        desktopSize = size
        for i in windows.indices where windows[i].maximized {
            windows[i].frame = maximizedFrame
        }
    }

    private var maximizedFrame: CGRect {
        CGRect(x: 0, y: Self.menuBarHeight, width: desktopSize.width,
               height: max(200, desktopSize.height - Self.menuBarHeight - Self.dockReserve))
    }

    func open(_ kind: AppKind, url: URL? = nil) {
        if kind.isSingleton, let existing = windows.first(where: { $0.kind == kind }) {
            restore(existing.id)
            return
        }
        var size = kind.defaultSize
        size.width = min(size.width, desktopSize.width - 16)
        size.height = min(size.height, desktopSize.height - Self.menuBarHeight - Self.dockReserve)
        let n = CGFloat(windows.count % 6)
        var origin = CGPoint(x: 24 + n * 30, y: Self.menuBarHeight + 16 + n * 30)
        origin.x = max(8, min(origin.x, desktopSize.width - size.width - 8))
        origin.y = max(Self.menuBarHeight, min(origin.y, desktopSize.height - size.height - 8))
        zCounter += 1
        windows.append(WindowState(kind: kind, url: url, frame: CGRect(origin: origin, size: size), z: zCounter))
    }

    func launch(_ kind: AppKind) {
        if let w = windows.last(where: { $0.kind == kind }) { restore(w.id) } else { open(kind) }
    }

    func focus(_ id: UUID) {
        guard let i = index(id) else { return }
        if windows[i].z == zCounter && !windows[i].minimized { return }
        zCounter += 1
        windows[i].z = zCounter
    }

    func restore(_ id: UUID) {
        guard let i = index(id) else { return }
        windows[i].minimized = false
        zCounter += 1
        windows[i].z = zCounter
    }

    func minimize(_ id: UUID) {
        guard let i = index(id) else { return }
        windows[i].minimized = true
    }

    func close(_ id: UUID) { windows.removeAll { $0.id == id } }
    func closeAll(_ kind: AppKind? = nil) {
        if let kind { windows.removeAll { $0.kind == kind } } else { windows.removeAll() }
    }
    func minimizeAll() { for i in windows.indices { windows[i].minimized = true } }

    func toggleMaximize(_ id: UUID) {
        guard let i = index(id) else { return }
        if windows[i].maximized {
            if let r = windows[i].restoreFrame { windows[i].frame = r }
            windows[i].maximized = false
        } else {
            windows[i].restoreFrame = windows[i].frame
            windows[i].frame = maximizedFrame
            windows[i].maximized = true
        }
    }

    func move(_ id: UUID, to origin: CGPoint) {
        guard let i = index(id) else { return }
        var o = origin
        let f = windows[i].frame
        o.y = max(Self.menuBarHeight, min(o.y, desktopSize.height - 44))
        o.x = max(-f.width + 90, min(o.x, desktopSize.width - 90))
        windows[i].frame.origin = o
        windows[i].maximized = false
    }

    func resize(_ id: UUID, to size: CGSize) {
        guard let i = index(id) else { return }
        let f = windows[i].frame
        let w = max(280, min(size.width, desktopSize.width - f.minX + 200))
        let h = max(200, min(size.height, desktopSize.height - f.minY + 100))
        windows[i].frame.size = CGSize(width: w, height: h)
        windows[i].maximized = false
    }
}

