import Foundation
import ImageIO
import SwiftUI

struct FileItem: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    let isDir: Bool
    let size: Int64
    let modified: Date?
    var name: String { url.lastPathComponent }
    var kind: FileKind { FileKind.of(url, isDir: isDir) }
}

enum FileKind {
    case folder, image, pdf, video, audio, text, other

    static func of(_ url: URL, isDir: Bool) -> FileKind {
        if isDir { return .folder }
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "heic", "heif", "webp", "bmp", "tif", "tiff": return .image
        case "pdf": return .pdf
        case "mp4", "mov", "m4v": return .video
        case "mp3", "m4a", "wav", "aac", "flac": return .audio
        case "txt", "md", "markdown", "json", "xml", "csv", "log", "yaml", "yml", "swift", "py", "js", "ts",
             "html", "htm", "css", "lua", "java", "c", "cpp", "h", "kt", "rs", "go", "sh", "ini", "cfg", "conf", "plist", "rtf":
            return .text
        default: return .other
        }
    }
}

enum FileStore {
    static let changed = Notification.Name("MacVibeFilesChanged")

    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    static var root: URL { documents.appendingPathComponent("Files", isDirectory: true) }
    static var downloads: URL { root.appendingPathComponent("Downloads", isDirectory: true) }

    static func bootstrap() {
        let fm = FileManager.default
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        for f in ["Desktop", "Documents", "Downloads", "Pictures"] {
            try? fm.createDirectory(at: root.appendingPathComponent(f, isDirectory: true), withIntermediateDirectories: true)
        }
        if !UserDefaults.standard.bool(forKey: "seeded") {
            let note = root.appendingPathComponent("Desktop/Welcome to MacVibe.txt")
            let text = "Welcome to MacVibe!\n\nEverything in the Files folder is shared with the iOS Files app:\nFiles > On My iPad > MacVibe > Files\n\nDrop files there from the Files app, or download them in the Browser."
            try? text.write(to: note, atomically: true, encoding: .utf8)
            UserDefaults.standard.set(true, forKey: "seeded")
        }
    }

    static func list(_ dir: URL) -> [FileItem] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        let items = urls.map { u -> FileItem in
            let v = try? u.resourceValues(forKeys: Set(keys))
            return FileItem(url: u, isDir: v?.isDirectory ?? false, size: Int64(v?.fileSize ?? 0), modified: v?.contentModificationDate)
        }
        return items.sorted {
            if $0.isDir != $1.isDir { return $0.isDir }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    static func uniqueURL(in dir: URL, name rawName: String) -> URL {
        let fm = FileManager.default
        let name = rawName.replacingOccurrences(of: "/", with: "_")
        var candidate = dir.appendingPathComponent(name)
        guard fm.fileExists(atPath: candidate.path) else { return candidate }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var i = 2
        while true {
            let n = ext.isEmpty ? "\(base) \(i)" : "\(base) \(i).\(ext)"
            candidate = dir.appendingPathComponent(n)
            if !fm.fileExists(atPath: candidate.path) { return candidate }
            i += 1
        }
    }

    static func notifyChanged() {
        DispatchQueue.main.async { NotificationCenter.default.post(name: changed, object: nil) }
    }
}

enum ThumbLoader {
    static func load(_ url: URL, maxPixel: CGFloat) async -> UIImage? {
        await Task.detached(priority: .utility) { () -> UIImage? in
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel
            ]
            guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
            return UIImage(cgImage: cg)
        }.value
    }
}

struct Thumb: View {
    let url: URL
    let size: CGFloat
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color.gray.opacity(0.2)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .task(id: url) { image = await ThumbLoader.load(url, maxPixel: size * 3) }
    }
}

struct FileIcon: View {
    let item: FileItem
    let size: CGFloat

    var body: some View {
        switch item.kind {
        case .image: Thumb(url: item.url, size: size)
        case .folder: sym("folder.fill", .blue)
        case .pdf: sym("doc.richtext.fill", .red)
        case .video: sym("film.fill", .purple)
        case .audio: sym("music.note", .pink)
        case .text: sym("doc.text.fill", .gray)
        case .other: sym("doc.fill", .secondary)
        }
    }

    private func sym(_ name: String, _ color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.8))
            .foregroundStyle(color)
            .frame(width: size, height: size)
    }
}
