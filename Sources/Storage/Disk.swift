import Foundation

protocol Record: Codable, Identifiable where ID == UUID {
    var id: UUID { get }
    var created: Date { get }
}

enum Disk {
    enum Bucket: String {
        case identities
        case imports
        case builds
    }

    static let base: URL = {
        let url = URL.documentsDirectory.appendingPathComponent("Workspace", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static var tlsFolder: URL {
        let url = base.appendingPathComponent("tls", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func bucketURL(_ bucket: Bucket) -> URL {
        let url = base.appendingPathComponent(bucket.rawValue, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func directory(_ bucket: Bucket, _ id: UUID) -> URL {
        bucketURL(bucket).appendingPathComponent(id.uuidString, isDirectory: true)
    }

    static func loadAll<T: Record>(_ bucket: Bucket) -> [T] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: bucketURL(bucket), includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return folders
            .compactMap { try? decoder.decode(T.self, from: Data(contentsOf: $0.appendingPathComponent("meta.json"))) }
            .sorted { $0.created > $1.created }
    }

    static func write<T: Record>(_ record: T, in bucket: Bucket) throws {
        let folder = directory(bucket, record.id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(record).write(to: folder.appendingPathComponent("meta.json"), options: .atomic)
    }

    static func erase(_ bucket: Bucket, _ id: UUID) {
        try? FileManager.default.removeItem(at: directory(bucket, id))
    }
}
