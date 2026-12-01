import Foundation

@MainActor
final class Workspace: ObservableObject {
    @Published private(set) var identities: [SigningIdentity] = []
    @Published private(set) var packages: [ImportedPackage] = []
    @Published private(set) var builds: [SignedBuild] = []
    @Published var activeIdentityID: UUID? {
        didSet { UserDefaults.standard.set(activeIdentityID?.uuidString, forKey: "workspace.activeIdentity") }
    }

    init() {
        identities = Disk.loadAll(.identities)
        packages = Disk.loadAll(.imports)
        builds = Disk.loadAll(.builds)
        if let raw = UserDefaults.standard.string(forKey: "workspace.activeIdentity") {
            activeIdentityID = UUID(uuidString: raw)
        }
    }

    var activeIdentity: SigningIdentity? {
        identities.first { $0.id == activeIdentityID } ?? identities.first
    }

    func addIdentity(label: String, details: ProfileDetails, secret: String, keyData: Data, profileData: Data) throws {
        let identity = SigningIdentity(
            id: UUID(),
            created: Date(),
            label: label,
            team: details.team,
            profileName: details.name,
            secret: secret,
            validUntil: details.expires
        )
        try FileManager.default.createDirectory(at: identity.folder, withIntermediateDirectories: true)
        try keyData.write(to: identity.keyFile)
        try profileData.write(to: identity.profileFile)
        try Disk.write(identity, in: .identities)
        identities.insert(identity, at: 0)
        if activeIdentityID == nil { activeIdentityID = identity.id }
    }

    func remove(_ identity: SigningIdentity) {
        Disk.erase(.identities, identity.id)
        identities.removeAll { $0.id == identity.id }
        if activeIdentityID == identity.id { activeIdentityID = identities.first?.id }
    }

    func register(_ package: ImportedPackage) throws {
        try Disk.write(package, in: .imports)
        packages.insert(package, at: 0)
    }

    func remove(_ package: ImportedPackage) {
        Disk.erase(.imports, package.id)
        packages.removeAll { $0.id == package.id }
    }

    func register(_ build: SignedBuild) throws {
        try Disk.write(build, in: .builds)
        builds.insert(build, at: 0)
    }

    func remove(_ build: SignedBuild) {
        Disk.erase(.builds, build.id)
        builds.removeAll { $0.id == build.id }
    }
}
