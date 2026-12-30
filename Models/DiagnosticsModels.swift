import Foundation

public struct ServiceHealthRecord: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let endpointHost: String
    public var status: DataSourceOrigin
    public var lastSuccessAt: Date?
    public var lastErrorMessage: String?
    public var lastLatencyMs: Int?
    public var authRequirement: String
}

public struct RequestLogEntry: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let source: String
    public let urlPath: String
    public let statusCode: Int?
    public let latencyMs: Int
    public let success: Bool
    public let errorDetail: String?

    public init(
        timestamp: Date = Date(),
        source: String,
        urlPath: String,
        statusCode: Int?,
        latencyMs: Int,
        success: Bool,
        errorDetail: String? = nil
    ) {
        self.id = UUID()
        self.timestamp = timestamp
        self.source = source
        self.urlPath = urlPath
        self.statusCode = statusCode
        self.latencyMs = latencyMs
        self.success = success
        self.errorDetail = errorDetail
    }
}

public struct CacheStatistics: Hashable, Sendable {
    public let diskFileCount: Int
    public let diskSizeBytes: Int64
    public let swiftDataCacheCount: Int
    public let memoryItemCount: Int

    public var formattedDiskSize: String {
        ByteCountFormatter.string(fromByteCount: diskSizeBytes, countStyle: .file)
    }
}
