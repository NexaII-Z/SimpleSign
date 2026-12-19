import SwiftUI

struct SettingsForm: View {
    @AppStorage("dark") private var dark = true
    @AppStorage("liquidGlass") private var glass = true
    @AppStorage("wallpaper") private var wallpaper = Wallpaper.aurora.rawValue
    @AppStorage("cursorTouch") private var cursorTouch = true
    @AppStorage("cursorMouse") private var cursorMouse = false
    @AppStorage("cursorSize") private var cursorSize = 1.0
    @AppStorage("dockSize") private var dockSize = 54.0

    var body: some View {
        Form {
            Section("Appearance") {
                Toggle("Dark mode", isOn: $dark)
                Toggle("Liquid Glass", isOn: $glass)
                Text("Real Liquid Glass needs iOS 26 or newer. Older versions use a frosted blur.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Wallpaper") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 10)], spacing: 10) {
                    ForEach(Wallpaper.allCases) { wp in
                        WallpaperView(name: wp.rawValue)
                            .frame(height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(wallpaper == wp.rawValue ? Color.blue : Color.clear, lineWidth: 3)
                            )
                            .overlay(alignment: .bottomLeading) {
                                Text(wp.title).font(.caption2.weight(.semibold)).foregroundStyle(.white).padding(5)
                            }
                            .onTapGesture { wallpaper = wp.rawValue }
                    }
                }
                .padding(.vertical, 4)
            }
            Section("Pointer") {
                Toggle("Show cursor when using finger", isOn: $cursorTouch)
                Toggle("Show cursor for Bluetooth mouse", isOn: $cursorMouse)
                HStack {
                    Text("Size")
                    Slider(value: $cursorSize, in: 0.7...2.2)
                }
                Text("iPadOS already draws its own pointer for a mouse, so the extra cursor is off by default for it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Dock") {
                HStack {
                    Text("Icon size")
                    Slider(value: $dockSize, in: 40...80)
                }
            }
            Section("Storage") {
                LabeledContent("Files folder", value: "Files app › On My iPad › MacVibe › Files")
            }
            Section("About") {
                LabeledContent("MacVibe", value: "1.0")
            }
        }
    }
}
