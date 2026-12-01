import UIKit
import ZIPFoundation

enum PackageReader {
    static func ingest(archive source: URL) throws -> ImportedPackage {
        guard ["ipa", "tipa"].contains(source.pathExtension.lowercased()) else {
            throw EngineError.notAnArchive
        }

        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        let files = FileManager.default
        var package = ImportedPackage(id: UUID(), created: Date(), title: "", bundleID: "", version: "")
        try files.createDirectory(at: package.contents, withIntermediateDirectories: true)

        do {
            try files.unzipItem(at: source, to: package.contents)
            guard let bundle = package.bundle else { throw EngineError.missingBundle }

            let info = try InfoPlist(contentsOf: bundle.appendingPathComponent("Info.plist"))
            package.title = info.text("CFBundleDisplayName") ?? info.text("CFBundleName") ?? bundle.deletingPathExtension().lastPathComponent
            package.bundleID = info.text("CFBundleIdentifier") ?? ""
            package.version = info.text("CFBundleShortVersionString") ?? info.text("CFBundleVersion") ?? ""

            if let png = largestIcon(in: bundle, info: info)?.pngData() {
                try? png.write(to: package.artwork)
            }
            return package
        } catch {
            try? files.removeItem(at: package.folder)
            throw error
        }
    }

    private static func largestIcon(in bundle: URL, info: InfoPlist) -> UIImage? {
        var stems = ["AppIcon"]
        if
            let icons = info.values["CFBundleIcons"] as? [String: Any],
            let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
            let names = primary["CFBundleIconFiles"] as? [String] {
            stems += names
        }
        if let names = info.values["CFBundleIconFiles"] as? [String] { stems += names }

        let entries = (try? FileManager.default.contentsOfDirectory(atPath: bundle.path)) ?? []
        let candidates = entries.filter { name in
            name.lowercased().hasSuffix(".png") && stems.contains { name.hasPrefix($0) }
        }

        var winner: UIImage?
        var winnerPixels: CGFloat = 0
        for name in candidates {
            guard let image = UIImage(contentsOfFile: bundle.appendingPathComponent(name).path) else { continue }
            let pixels = image.size.width * image.size.height * image.scale * image.scale
            if pixels > winnerPixels {
                winner = image
                winnerPixels = pixels
            }
        }
        return winner
    }
}
