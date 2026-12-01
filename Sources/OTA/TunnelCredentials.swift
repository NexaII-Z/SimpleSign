import Foundation
import NIOSSL

enum TunnelCredentials {
    static let hostName = "local.backloop.dev"

    static func files() -> (cert: URL, key: URL)? {
        let refreshedCert = Disk.tlsFolder.appendingPathComponent("ota.crt")
        let refreshedKey = Disk.tlsFolder.appendingPathComponent("ota.key")
        let manager = FileManager.default
        if manager.fileExists(atPath: refreshedCert.path), manager.fileExists(atPath: refreshedKey.path) {
            return (refreshedCert, refreshedKey)
        }
        guard
            let cert = Bundle.main.url(forResource: "ota", withExtension: "crt"),
            let key = Bundle.main.url(forResource: "ota", withExtension: "key")
        else { return nil }
        return (cert, key)
    }

    static func refresh() async {
        do {
            async let cert = download("backloop.dev-cert.crt")
            async let keyA = download("backloop.dev-key.part1.pem")
            async let keyB = download("backloop.dev-key.part2.pem")
            let (certData, partA, partB) = try await (cert, keyA, keyB)

            let folder = Disk.tlsFolder
            let stagedCert = folder.appendingPathComponent("ota.crt.staged")
            let stagedKey = folder.appendingPathComponent("ota.key.staged")
            try certData.write(to: stagedCert)
            try (partA + partB).write(to: stagedKey)

            let usable = ((try? NIOSSLCertificate.fromPEMFile(stagedCert.path))?.isEmpty == false)
                && ((try? NIOSSLPrivateKey(file: stagedKey.path, format: .pem)) != nil)

            guard usable else {
                try? FileManager.default.removeItem(at: stagedCert)
                try? FileManager.default.removeItem(at: stagedKey)
                return
            }

            for (staged, name) in [(stagedCert, "ota.crt"), (stagedKey, "ota.key")] {
                let target = folder.appendingPathComponent(name)
                try? FileManager.default.removeItem(at: target)
                try FileManager.default.moveItem(at: staged, to: target)
            }
        } catch {
            return
        }
    }

    private static func download(_ name: String) async throws -> Data {
        var request = URLRequest(url: URL(string: "https://backloop.dev/\(name)")!)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
