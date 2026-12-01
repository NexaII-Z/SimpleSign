import Foundation

struct ImportedPackage: Record, Hashable {
    let id: UUID
    let created: Date
    var title: String
    var bundleID: String
    var version: String

    var folder: URL { Disk.directory(.imports, id) }
    var contents: URL { folder.appendingPathComponent("contents", isDirectory: true) }
    var artwork: URL { folder.appendingPathComponent("artwork.png") }

    var bundle: URL? {
        let payload = contents.appendingPathComponent("Payload", isDirectory: true)
        let entries = (try? FileManager.default.contentsOfDirectory(at: payload, includingPropertiesForKeys: nil)) ?? []
        return entries.first { $0.pathExtension == "app" }
    }
}
