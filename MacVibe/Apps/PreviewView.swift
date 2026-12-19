import SwiftUI
import AVKit
import PDFKit
import UniformTypeIdentifiers

struct PDFKitView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.document = PDFDocument(url: url)
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {
        if v.document?.documentURL != url { v.document = PDFDocument(url: url) }
    }
}

struct PreviewView: View {
    let url: URL?
    @State private var current: URL?
    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var importing = false
    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(.secondarySystemBackground)
            if let current {
                viewer(current)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled").font(.system(size: 40)).foregroundStyle(.secondary)
                    Text("Nothing open").foregroundStyle(.secondary)
                    Button("Open…") { importing = true }.buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if current != nil {
                Button { importing = true } label: {
                    Label("Open", systemImage: "folder").font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                }
                .buttonStyle(.plain)
                .vibeGlass(in: Capsule(), interactive: true)
                .padding(10)
            }
        }
        .onAppear { if current == nil { current = url } }
        .task(id: current) { load() }
        .onDisappear { player?.pause() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image, .pdf, .movie, .audio], allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let u = urls.first else { return }
            let ok = u.startAccessingSecurityScopedResource()
            let copy = FileStore.uniqueURL(in: FileManager.default.temporaryDirectory, name: u.lastPathComponent)
            try? FileManager.default.copyItem(at: u, to: copy)
            if ok { u.stopAccessingSecurityScopedResource() }
            current = copy
        }
    }

    @ViewBuilder
    private func viewer(_ u: URL) -> some View {
        switch FileKind.of(u, isDir: false) {
        case .image:
            GeometryReader { geo in
                ScrollView([.horizontal, .vertical]) {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(width: geo.size.width * scale, height: geo.size.height * scale)
                    }
                }
                .gesture(
                    MagnifyGesture()
                        .onChanged { scale = max(1, min(6, baseScale * $0.magnification)) }
                        .onEnded { _ in baseScale = scale }
                )
            }
        case .pdf:
            PDFKitView(url: u)
        case .video, .audio:
            if let player { VideoPlayer(player: player) }
        default:
            Text("No preview for this file type").foregroundStyle(.secondary)
        }
    }

    private func load() {
        scale = 1; baseScale = 1
        player?.pause(); player = nil; image = nil
        guard let u = current else { return }
        switch FileKind.of(u, isDir: false) {
        case .image: image = UIImage(contentsOfFile: u.path)
        case .video, .audio: player = AVPlayer(url: u)
        default: break
        }
    }
}
