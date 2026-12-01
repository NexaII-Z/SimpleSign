import Foundation

struct InfoPlist {
    var values: [String: Any]

    init(contentsOf url: URL) throws {
        let data = try Data(contentsOf: url)
        let parsed = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let dictionary = parsed as? [String: Any] else {
            throw EngineError.unreadableInfoPlist
        }
        values = dictionary
    }

    func text(_ key: String) -> String? {
        values[key] as? String
    }

    func save(to url: URL) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0)
        try data.write(to: url, options: .atomic)
    }
}

enum EngineError: LocalizedError {
    case notAnArchive
    case missingBundle
    case unreadableInfoPlist
    case signingRejected(String?)

    var errorDescription: String? {
        switch self {
        case .notAnArchive:
            return "Pick an .ipa file."
        case .missingBundle:
            return "This archive has no Payload/*.app inside."
        case .unreadableInfoPlist:
            return "The app's Info.plist could not be read."
        case .signingRejected(let reason):
            return reason ?? "Signing failed. Make sure the certificate, its password and the profile belong together."
        }
    }
}
