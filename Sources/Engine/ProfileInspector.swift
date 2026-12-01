import Foundation
import Security

struct ProfileDetails {
    var name: String
    var team: String
    var expires: Date
}

enum IdentityError: LocalizedError {
    case profileUnreadable
    case wrongPassword

    var errorDescription: String? {
        switch self {
        case .profileUnreadable: return "That .mobileprovision file could not be read."
        case .wrongPassword: return "The password for the .p12 is wrong."
        }
    }
}

enum ProfileInspector {
    static func inspect(profile data: Data) throws -> ProfileDetails {
        guard
            let open = data.range(of: Data("<?xml".utf8)),
            let close = data.range(of: Data("</plist>".utf8), options: .backwards)
        else { throw IdentityError.profileUnreadable }

        let xml = data.subdata(in: open.lowerBound..<close.upperBound)
        guard
            let parsed = try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil),
            let plist = parsed as? [String: Any],
            let expires = plist["ExpirationDate"] as? Date
        else { throw IdentityError.profileUnreadable }

        return ProfileDetails(
            name: plist["Name"] as? String ?? "Provisioning profile",
            team: plist["TeamName"] as? String ?? "Unknown team",
            expires: expires
        )
    }

    static func confirmSecret(_ secret: String, for p12: Data) throws {
        var imported: CFArray?
        let status = SecPKCS12Import(p12 as CFData, [kSecImportExportPassphrase as String: secret] as CFDictionary, &imported)
        if status == errSecAuthFailed { throw IdentityError.wrongPassword }
    }
}
