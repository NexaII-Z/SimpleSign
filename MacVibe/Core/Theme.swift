import SwiftUI

struct VibeGlass<S: Shape>: ViewModifier {
    @AppStorage("liquidGlass") private var enabled = true
    let shape: S
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if enabled {
                if interactive {
                    content.glassEffect(.regular.interactive(), in: shape)
                } else {
                    content.glassEffect(.regular, in: shape)
                }
            } else {
                fallback(content)
            }
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    private func fallback(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 0.6))
    }
}

extension View {
    func vibeGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        modifier(VibeGlass(shape: shape, interactive: interactive))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

enum Wallpaper: String, CaseIterable, Identifiable {
    case aurora, dusk, ocean, graphite, bloom, forest
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var colors: [Color] {
        switch self {
        case .aurora: return [Color(hex: 0x0B1026), Color(hex: 0x3A2E8F), Color(hex: 0x1FA2A6), Color(hex: 0x7A3BD1)]
        case .dusk: return [Color(hex: 0x1B1030), Color(hex: 0xC2467A), Color(hex: 0xF29D52), Color(hex: 0x5B2A86)]
        case .ocean: return [Color(hex: 0x031B34), Color(hex: 0x0F6BA8), Color(hex: 0x29C2D6), Color(hex: 0x0A3C6B)]
        case .graphite: return [Color(hex: 0x0E0E10), Color(hex: 0x2C2C34), Color(hex: 0x5A5A66), Color(hex: 0x1A1A20)]
        case .bloom: return [Color(hex: 0x2A0E2E), Color(hex: 0xD6428F), Color(hex: 0xFF8A65), Color(hex: 0x7B2FBF)]
        case .forest: return [Color(hex: 0x06210F), Color(hex: 0x1F7A4A), Color(hex: 0x9AD66B), Color(hex: 0x0E4A2B)]
        }
    }
}

struct WallpaperView: View {
    let name: String
    var body: some View {
        let wp = Wallpaper(rawValue: name) ?? .aurora
        ZStack {
            LinearGradient(colors: [wp.colors[0], wp.colors[3]], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [wp.colors[1].opacity(0.85), .clear], center: .topTrailing, startRadius: 10, endRadius: 650)
            RadialGradient(colors: [wp.colors[2].opacity(0.6), .clear], center: .bottomLeading, startRadius: 10, endRadius: 750)
        }
    }
}

enum AppKind: String, CaseIterable, Identifiable {
    case finder, browser, textEdit, preview, calculator, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .finder: return "Finder"
        case .browser: return "Browser"
        case .textEdit: return "TextEdit"
        case .preview: return "Preview"
        case .calculator: return "Calculator"
        case .settings: return "System Settings"
        }
    }
    var symbol: String {
        switch self {
        case .finder: return "face.smiling.fill"
        case .browser: return "safari.fill"
        case .textEdit: return "doc.text.fill"
        case .preview: return "eye.fill"
        case .calculator: return "plus.forwardslash.minus"
        case .settings: return "gearshape.fill"
        }
    }
    var gradient: [Color] {
        switch self {
        case .finder: return [Color(hex: 0x58C5FF), Color(hex: 0x1368E8)]
        case .browser: return [Color(hex: 0x5AD0FF), Color(hex: 0x1C7BFF)]
        case .textEdit: return [Color(hex: 0xF5F5F7), Color(hex: 0xB9BCC4)]
        case .preview: return [Color(hex: 0x6EE7B7), Color(hex: 0x0E9F6E)]
        case .calculator: return [Color(hex: 0xFFB347), Color(hex: 0xE8590C)]
        case .settings: return [Color(hex: 0x9CA3AF), Color(hex: 0x4B5563)]
        }
    }
    var defaultSize: CGSize {
        switch self {
        case .finder: return CGSize(width: 700, height: 460)
        case .browser: return CGSize(width: 880, height: 600)
        case .textEdit: return CGSize(width: 560, height: 420)
        case .preview: return CGSize(width: 620, height: 470)
        case .calculator: return CGSize(width: 290, height: 430)
        case .settings: return CGSize(width: 580, height: 540)
        }
    }
    var isSingleton: Bool { self == .calculator || self == .settings }
}
