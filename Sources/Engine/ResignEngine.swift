import Foundation
import ZsignSwift
import ZIPFoundation

enum ResignEngine {
    static func run(package: ImportedPackage, identity: SigningIdentity, plan: ResignPlan) throws -> SignedBuild {
        let files = FileManager.default
        guard let original = package.bundle else { throw EngineError.missingBundle }

        let scratch = files.temporaryDirectory.appendingPathComponent("resign-\(UUID().uuidString)", isDirectory: true)
        let payload = scratch.appendingPathComponent("Payload", isDirectory: true)
        try files.createDirectory(at: payload, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: scratch) }

        let bundle = payload.appendingPathComponent(original.lastPathComponent)
        try files.copyItem(at: original, to: bundle)

        try BundleEditor.apply(plan, to: bundle)

        for leftover in ["_CodeSignature", "embedded.mobileprovision"] {
            try? files.removeItem(at: bundle.appendingPathComponent(leftover))
        }

        var rejection: Error?
        _ = Zsign.sign(
            appPath: bundle.path,
            provisionPath: identity.profileFile.path,
            p12Path: identity.keyFile.path,
            p12Password: identity.secret,
            entitlementsPath: "",
            customIdentifier: plan.bundleID,
            customName: plan.displayName,
            customVersion: plan.version,
            removeProvision: false,
            completion: { _, error in
                rejection = error
            }
        )

        if let rejection { throw EngineError.signingRejected(rejection.localizedDescription) }
        guard files.fileExists(atPath: bundle.appendingPathComponent("_CodeSignature").path) else {
            throw EngineError.signingRejected(nil)
        }

        let result = try? InfoPlist(contentsOf: bundle.appendingPathComponent("Info.plist"))
        let build = SignedBuild(
            id: UUID(),
            created: Date(),
            title: plan.displayName.isEmpty ? (result?.text("CFBundleDisplayName") ?? package.title) : plan.displayName,
            bundleID: result?.text("CFBundleIdentifier") ?? package.bundleID,
            version: result?.text("CFBundleShortVersionString") ?? package.version,
            identityLabel: identity.label
        )

        try files.createDirectory(at: build.folder, withIntermediateDirectories: true)
        do {
            try files.zipItem(at: payload, to: build.archive, shouldKeepParent: true, compressionMethod: .deflate)
            if let png = plan.artwork?.pngData() {
                try png.write(to: build.artwork)
            } else if files.fileExists(atPath: package.artwork.path) {
                try files.copyItem(at: package.artwork, to: build.artwork)
            }
        } catch {
            try? files.removeItem(at: build.folder)
            throw error
        }
        return build
    }
}
