import Foundation
import UIKit
import Vapor
import NIOSSL

enum OTAError: LocalizedError {
    case noCredentials

    var errorDescription: String? {
        "The install server's certificate is missing. Rebuild the app, or connect to the internet and try again."
    }
}

final class OTAInstaller: ObservableObject {
    enum Phase: Equatable {
        case preparing
        case awaitingPrompt
        case manifestServed
        case transferring
        case delivered
        case failed(String)
    }

    @Published private(set) var phase: Phase = .preparing

    private let build: SignedBuild
    private let token = UUID().uuidString.lowercased()
    private let port = Int.random(in: 4000...8000)
    private var server: Application?
    private var keepAliveTask: UIBackgroundTaskIdentifier = .invalid

    init(build: SignedBuild) {
        self.build = build
    }

    deinit { shutdown() }

    private func address(_ file: String) -> String {
        "https://\(TunnelCredentials.hostName):\(port)/\(token)/\(file)"
    }

    private var manifest: Data {
        let document: [String: Any] = [
            "items": [[
                "assets": [
                    ["kind": "software-package", "url": address("package.ipa")],
                    ["kind": "display-image", "url": address("icon.png")]
                ],
                "metadata": [
                    "bundle-identifier": build.bundleID,
                    "bundle-version": build.version,
                    "kind": "software",
                    "title": build.title
                ]
            ]]
        ]
        return (try? PropertyListSerialization.data(fromPropertyList: document, format: .xml, options: 0)) ?? Data()
    }

    private var icon: Data {
        if let data = try? Data(contentsOf: build.artwork) { return data }
        let side: CGFloat = 120
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            UIColor.systemGray3.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        }.pngData() ?? Data()
    }

    func begin() {
        guard server == nil, phase == .preparing else { return }
        Task {
            await TunnelCredentials.refresh()
            await MainActor.run { self.boot() }
        }
    }

    func shutdown() {
        if let running = server {
            running.server.shutdown()
            running.shutdown()
            server = nil
        }
        SilentAudio.shared.end()
        if keepAliveTask != .invalid {
            let task = keepAliveTask
            keepAliveTask = .invalid
            DispatchQueue.main.async { UIApplication.shared.endBackgroundTask(task) }
        }
    }

    private func boot() {
        do {
            guard let credentials = TunnelCredentials.files() else { throw OTAError.noCredentials }
            let chain = try NIOSSLCertificate.fromPEMFile(credentials.cert.path).map { NIOSSLCertificateSource.certificate($0) }
            let key = try NIOSSLPrivateKey(file: credentials.key.path, format: .pem)

            let app = Application(.production)
            app.threadPool = .init(numberOfThreads: 1)
            app.http.server.configuration.tlsConfiguration = try TLSConfiguration.makeServerConfiguration(
                certificateChain: chain,
                privateKey: .privateKey(key)
            )
            app.http.server.configuration.hostname = "127.0.0.1"
            app.http.server.configuration.port = port
            app.http.server.configuration.tcpNoDelay = true
            addRoutes(to: app)
            try app.server.start()
            server = app

            SilentAudio.shared.begin()
            keepAliveTask = UIApplication.shared.beginBackgroundTask(withName: "ota-install") { [weak self] in
                self?.shutdown()
            }

            publish(.awaitingPrompt)
            if let link = URL(string: "itms-services://?action=download-manifest&url=\(address("manifest.plist"))") {
                UIApplication.shared.open(link)
            }
        } catch {
            publish(.failed(error.localizedDescription))
        }
    }

    private func addRoutes(to app: Application) {
        app.get(.constant(token), "manifest.plist") { [weak self] _ -> Response in
            guard let self else { return Response(status: .gone) }
            self.publish(.manifestServed)
            return Response(status: .ok, headers: ["Content-Type": "text/xml"], body: .init(data: self.manifest))
        }

        app.get(.constant(token), "icon.png") { [weak self] _ -> Response in
            guard let self else { return Response(status: .gone) }
            return Response(status: .ok, headers: ["Content-Type": "image/png"], body: .init(data: self.icon))
        }

        app.get(.constant(token), "package.ipa") { [weak self] req -> Response in
            guard let self else { return Response(status: .gone) }
            self.publish(.transferring)
            return req.fileio.streamFile(at: self.build.archive.path) { outcome in
                switch outcome {
                case .success:
                    self.publish(.delivered)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 15) { self.shutdown() }
                case .failure(let error):
                    self.publish(.failed(error.localizedDescription))
                }
            }
        }
    }

    private func publish(_ next: Phase) {
        DispatchQueue.main.async { self.phase = next }
    }
}
