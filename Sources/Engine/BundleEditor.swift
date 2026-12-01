import UIKit

enum BundleEditor {
    private static let artworkStem = "SSArtwork"

    static func apply(_ plan: ResignPlan, to bundle: URL) throws {
        let files = FileManager.default
        let plistURL = bundle.appendingPathComponent("Info.plist")
        var info = try InfoPlist(contentsOf: plistURL)

        if plan.exposeFiles {
            info.values["UIFileSharingEnabled"] = true
            info.values["LSSupportsOpeningDocumentsInPlace"] = true
        }
        if plan.promotion { info.values["CADisableMinimumFrameDurationOnPhone"] = true }
        if plan.padFullscreen { info.values["UIRequiresFullScreen"] = true }
        if plan.dropDeviceLimit { info.values["UISupportedDevices"] = nil }
        if plan.dropURLSchemes { info.values["CFBundleURLTypes"] = nil }

        if let artwork = plan.artwork {
            try writeArtwork(artwork, into: bundle)
            info.values["CFBundleIcons"] = iconDictionary(files: ["\(artworkStem)60x60"])
            info.values["CFBundleIcons~ipad"] = iconDictionary(files: ["\(artworkStem)60x60", "\(artworkStem)76x76"])
        }

        try info.save(to: plistURL)

        if !plan.displayName.isEmpty {
            renameInLocalizations(plan.displayName, bundle: bundle)
        }
        if plan.dropExtensions {
            for folder in ["PlugIns", "Extensions"] {
                try? files.removeItem(at: bundle.appendingPathComponent(folder))
            }
        }
        if plan.dropWatch {
            for item in ["Watch", "com.apple.WatchPlaceholder"] {
                try? files.removeItem(at: bundle.appendingPathComponent(item))
            }
        }
    }

    private static func iconDictionary(files: [String]) -> [String: Any] {
        ["CFBundlePrimaryIcon": ["CFBundleIconFiles": files]]
    }

    private static func writeArtwork(_ image: UIImage, into bundle: URL) throws {
        let outputs: [(side: Int, file: String)] = [
            (120, "\(artworkStem)60x60@2x.png"),
            (152, "\(artworkStem)76x76@2x~ipad.png")
        ]
        for output in outputs {
            guard let data = image.squared(side: output.side).pngData() else { continue }
            try data.write(to: bundle.appendingPathComponent(output.file))
        }
    }

    private static func renameInLocalizations(_ name: String, bundle: URL) {
        let files = FileManager.default
        let entries = (try? files.contentsOfDirectory(at: bundle, includingPropertiesForKeys: nil)) ?? []
        for folder in entries where folder.pathExtension == "lproj" {
            let strings = folder.appendingPathComponent("InfoPlist.strings")
            guard
                let data = try? Data(contentsOf: strings),
                let parsed = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
                var table = parsed as? [String: Any]
            else { continue }
            table["CFBundleDisplayName"] = name
            if let updated = try? PropertyListSerialization.data(fromPropertyList: table, format: .xml, options: 0) {
                try? updated.write(to: strings, options: .atomic)
            }
        }
    }
}
