import SwiftUI
import Observation

@Observable
final class CursorState {
    enum Source { case none, touch, mouse }
    var position = CGPoint(x: -100, y: -100)
    var source: Source = .none
    @ObservationIgnored private var lastHover = Date.distantPast

    func hover(_ p: CGPoint) {
        lastHover = Date()
        position = p
        source = .mouse
    }

    func touch(_ p: CGPoint) {
        position = p
        source = Date().timeIntervalSince(lastHover) < 0.6 ? .mouse : .touch
    }
}

struct CursorShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 14, sy = rect.height / 21
        let raw: [(CGFloat, CGFloat)] = [(0, 0), (0, 17), (4.5, 13), (7.5, 20), (10, 19), (7, 12), (12.5, 12)]
        let pts = raw.map { CGPoint(x: $0.0 * sx, y: $0.1 * sy) }
        var p = Path()
        p.move(to: pts[0])
        for pt in pts.dropFirst() { p.addLine(to: pt) }
        p.closeSubpath()
        return p
    }
}

struct CursorOverlay: View {
    @Environment(CursorState.self) private var cursor
    @AppStorage("cursorTouch") private var showTouch = true
    @AppStorage("cursorMouse") private var showMouse = false
    @AppStorage("cursorSize") private var scale = 1.0

    var body: some View {
        let show = (cursor.source == .touch && showTouch) || (cursor.source == .mouse && showMouse)
        ZStack(alignment: .topLeading) {
            if show {
                CursorShape()
                    .fill(Color.white)
                    .overlay(CursorShape().stroke(Color.black, lineWidth: 1.3))
                    .frame(width: 14 * scale, height: 21 * scale)
                    .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
                    .offset(x: cursor.position.x, y: cursor.position.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}
