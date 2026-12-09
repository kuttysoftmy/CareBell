import Foundation

public protocol StorePersisting: Sendable {
    func load() -> CareBellStoreData
    func save(_ data: CareBellStoreData) throws
    func reset() throws -> CareBellStoreData
}

public final class PersistenceStore: StorePersisting, @unchecked Sendable {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = appSupport
                .appendingPathComponent("CareBell", isDirectory: true)
                .appendingPathComponent("carebell-state.json")
        }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func load() -> CareBellStoreData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return CareBellStoreData()
        }
        do {
            let raw = try Data(contentsOf: fileURL)
            var decoded = try decoder.decode(CareBellStoreData.self, from: raw)
            decoded.sanitize()
            return decoded
        } catch {
            return CareBellStoreData()
        }
    }

    public func save(_ data: CareBellStoreData) throws {
        var clean = data
        clean.sanitize()
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoded = try encoder.encode(clean)
        try encoded.write(to: fileURL, options: [.atomic])
    }

    public func reset() throws -> CareBellStoreData {
        let fresh = CareBellStoreData()
        try save(fresh)
        return fresh
    }
}
