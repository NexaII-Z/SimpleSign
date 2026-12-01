import Foundation

struct SigningIdentity: Record, Hashable {
    let id: UUID
    let created: Date
    var label: String
    var team: String
    var profileName: String
    var secret: String
    var validUntil: Date

    var folder: URL { Disk.directory(.identities, id) }
    var keyFile: URL { folder.appendingPathComponent("identity.p12") }
    var profileFile: URL { folder.appendingPathComponent("profile.mobileprovision") }
    var hasExpired: Bool { validUntil < Date() }
}
