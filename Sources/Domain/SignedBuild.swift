import Foundation

struct SignedBuild: Record, Hashable {
    let id: UUID
    let created: Date
    var title: String
    var bundleID: String
    var version: String
    var identityLabel: String

    var folder: URL { Disk.directory(.builds, id) }
    var archive: URL { folder.appendingPathComponent("build.ipa") }
    var artwork: URL { folder.appendingPathComponent("artwork.png") }
}
