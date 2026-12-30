import Foundation
import CryptoKit

/// Dual-tier memory + disk cache supporting TTL freshness checks and stale-while-offline retrieval.
public actor CacheManager {
    public static let shared = CacheManager()

    private struct CacheEnvelope: Codable {
        let sourceName: String
        let storedAt: Date
        let ttl: TimeInterval
        let payload: Data
    }

    public struct CacheLookupResult<T: Sendable>: Sendable {
        public let value: T
        public let storedAt: Date
        public let isExpired: Bool
        public let sourceName: String
    }

    private let fileManager = FileManager.default
    private let cacheDirectory: URL
    private let memoryCache = NSCache<NSString, NSData>()

    public init(customDirectory: URL? = nil) {
        if let customDirectory {
            self.cacheDirectory = customDirectory
        } else {
            let base = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.cacheDirectory = base.appendingPathComponent("StormScopeCache", isDirectory: true)
        }
        memoryCache.countLimit = 80
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    private func fileURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appendingPathComponent("\(digest).cache")
    }

    public func store<T: Codable>(_ value: T, forKey key: String, sourceName: String, ttl: TimeInterval) {
        guard let encoded = try? JSONEncoder().encode(value) else { return }
        let envelope = CacheEnvelope(sourceName: sourceName, storedAt: Date(), ttl: ttl, payload: encoded)
        guard let data = try? JSONEncoder().encode(envelope) else { return }
        memoryCache.setObject(data as NSData, forKey: key as NSString)
        let url = fileURL(for: key)
        try? data.write(to: url, options: .atomic)
    }

    public func storeRawData(_ data: Data, forKey key: String, sourceName: String, ttl: TimeInterval) {
        let envelope = CacheEnvelope(sourceName: sourceName, storedAt: Date(), ttl: ttl, payload: data)
        guard let wrapped = try? JSONEncoder().encode(envelope) else { return }
        memoryCache.setObject(wrapped as NSData, forKey: key as NSString)
        try? wrapped.write(to: fileURL(for: key), options: .atomic)
    }

    public func load<T: Codable & Sendable>(_ type: T.Type, forKey key: String, allowStale: Bool = true) -> CacheLookupResult<T>? {
        let rawEnvelopeData: Data?
        if let mem = memoryCache.object(forKey: key as NSString) {
            rawEnvelopeData = mem as Data
        } else {
            let url = fileURL(for: key)
            rawEnvelopeData = try? Data(contentsOf: url)
            if let loaded = rawEnvelopeData {
                memoryCache.setObject(loaded as NSData, forKey: key as NSString)
            }
        }
        guard let data = rawEnvelopeData,
              let envelope = try? JSONDecoder().decode(CacheEnvelope.self, from: data) else {
            return nil
        }
        let expired = Date().timeIntervalSince(envelope.storedAt) > envelope.ttl
        if expired && !allowStale {
            return nil
        }
        guard let decoded = try? JSONDecoder().decode(T.self, from: envelope.payload) else {
            return nil
        }
        return CacheLookupResult(
            value: decoded,
            storedAt: envelope.storedAt,
            isExpired: expired,
            sourceName: envelope.sourceName
        )
    }

    public func loadRawData(forKey key: String, allowStale: Bool = true) -> CacheLookupResult<Data>? {
        let rawEnvelopeData: Data?
        if let mem = memoryCache.object(forKey: key as NSString) {
            rawEnvelopeData = mem as Data
        } else {
            rawEnvelopeData = try? Data(contentsOf: fileURL(for: key))
        }
        guard let data = rawEnvelopeData,
              let envelope = try? JSONDecoder().decode(CacheEnvelope.self, from: data) else {
            return nil
        }
        let expired = Date().timeIntervalSince(envelope.storedAt) > envelope.ttl
        if expired && !allowStale { return nil }
        return CacheLookupResult(
            value: envelope.payload,
            storedAt: envelope.storedAt,
            isExpired: expired,
            sourceName: envelope.sourceName
        )
    }

    public func remove(forKey key: String) {
        memoryCache.removeObject(forKey: key as NSString)
        try? fileManager.removeItem(at: fileURL(for: key))
    }

    public func clearAll() {
        memoryCache.removeAllObjects()
        if let items = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) {
            for item in items {
                try? fileManager.removeItem(at: item)
            }
        }
    }

    public func stats(swiftDataCount: Int = 0) -> CacheStatistics {
        var count = 0
        var totalSize: Int64 = 0
        if let items = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: [.fileSizeKey]) {
            for item in items {
                if let vals = try? item.resourceValues(forKeys: [.fileSizeKey]),
                   let size = vals.fileSize {
                    count += 1
                    totalSize += Int64(size)
                }
            }
        }
        return CacheStatistics(
            diskFileCount: count,
            diskSizeBytes: totalSize,
            swiftDataCacheCount: swiftDataCount,
            memoryItemCount: 0
        )
    }
}
