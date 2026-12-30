import Foundation

/// Thread-safe HTTP client with User-Agent compliance, per-host throttling, Retry-After handling,
/// exponential backoff, structured error mapping, and diagnostics logging.
public actor APIClient {
    public static let shared = APIClient()

    private let session: URLSession
    private var lastHostRequestTime: [String: Date] = [:]
    private let minHostInterval: TimeInterval = 0.25 // gentle rate limiting for public APIs
    private let maxRetries: Int = 2

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 18
            config.timeoutIntervalForResource = 35
            config.httpMaximumConnectionsPerHost = 4
            config.waitsForConnectivity = false
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
    }

    public struct RawResponse: Sendable {
        public let data: Data
        public let statusCode: Int
        public let headers: [AnyHashable: Any]

        public func headerValue(_ name: String) -> String? {
            for (k, v) in headers {
                if String(describing: k).caseInsensitiveCompare(name) == .orderedSame {
                    return String(describing: v)
                }
            }
            return nil
        }
    }

    public func get(
        url: URL,
        sourceName: String,
        accept: String = "application/json",
        customHeaders: [String: String] = [:],
        bypassThrottle: Bool = false
    ) async throws -> RawResponse {
        let isOnline = await MainActor.run { NetworkMonitor.shared.isConnected }
        if !isOnline {
            await DiagnosticsStore.shared.recordRequest(
                source: sourceName,
                urlPath: url.path,
                statusCode: nil,
                latencyMs: 0,
                success: false,
                errorDetail: "Offline"
            )
            throw StormScopeError.offline
        }

        let host = url.host ?? sourceName
        if !bypassThrottle {
            await throttleIfNeeded(host: host)
        }

        var attempt = 0
        var lastError: StormScopeError = .unknown(source: sourceName, detail: "Unknown failure")

        while attempt <= maxRetries {
            let start = Date()
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue(StormConstants.userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue(accept, forHTTPHeaderField: "Accept")
            for (key, value) in customHeaders {
                request.setValue(value, forHTTPHeaderField: key)
            }

            do {
                let (data, response) = try await session.data(for: request)
                let latencyMs = Int(Date().timeIntervalSince(start) * 1000)

                guard let http = response as? HTTPURLResponse else {
                    throw StormScopeError.unknown(source: sourceName, detail: "Non-HTTP response")
                }

                if (200...299).contains(http.statusCode) {
                    await DiagnosticsStore.shared.recordRequest(
                        source: sourceName,
                        urlPath: url.path,
                        statusCode: http.statusCode,
                        latencyMs: latencyMs,
                        success: true
                    )
                    return RawResponse(data: data, statusCode: http.statusCode, headers: http.allHeaderFields)
                }

                if http.statusCode == 429 {
                    let retryStr = http.value(forHTTPHeaderField: "Retry-After")
                    let retrySecs = retryStr.flatMap(TimeInterval.init) ?? pow(2.0, Double(attempt + 1))
                    lastError = .rateLimited(source: sourceName, retryAfterSeconds: retrySecs)
                    await DiagnosticsStore.shared.recordRequest(
                        source: sourceName,
                        urlPath: url.path,
                        statusCode: 429,
                        latencyMs: latencyMs,
                        success: false,
                        errorDetail: "Rate limited"
                    )
                    if attempt < maxRetries {
                        try? await Task.sleep(nanoseconds: UInt64(min(retrySecs, 6.0) * 1_000_000_000))
                        attempt += 1
                        continue
                    }
                    throw lastError
                }

                let serverMsg = String(data: data.prefix(200), encoding: .utf8)
                lastError = .httpStatus(code: http.statusCode, source: sourceName, message: serverMsg)
                await DiagnosticsStore.shared.recordRequest(
                    source: sourceName,
                    urlPath: url.path,
                    statusCode: http.statusCode,
                    latencyMs: latencyMs,
                    success: false,
                    errorDetail: "HTTP \(http.statusCode)"
                )

                if (500...599).contains(http.statusCode) && attempt < maxRetries {
                    let backoff = pow(2.0, Double(attempt)) * 0.6
                    try? await Task.sleep(nanoseconds: UInt64(backoff * 1_000_000_000))
                    attempt += 1
                    continue
                }
                throw lastError
            } catch let error as StormScopeError {
                throw error
            } catch let urlError as URLError {
                let latencyMs = Int(Date().timeIntervalSince(start) * 1000)
                if urlError.code == .notConnectedToInternet || urlError.code == .networkConnectionLost {
                    lastError = .offline
                } else if urlError.code == .timedOut {
                    lastError = .timeout(source: sourceName)
                } else {
                    lastError = .unknown(source: sourceName, detail: urlError.localizedDescription)
                }
                await DiagnosticsStore.shared.recordRequest(
                    source: sourceName,
                    urlPath: url.path,
                    statusCode: nil,
                    latencyMs: latencyMs,
                    success: false,
                    errorDetail: lastError.errorDescription
                )
                if lastError.isRetryable && attempt < maxRetries {
                    let backoff = pow(2.0, Double(attempt)) * 0.7
                    try? await Task.sleep(nanoseconds: UInt64(backoff * 1_000_000_000))
                    attempt += 1
                    continue
                }
                throw lastError
            } catch {
                let latencyMs = Int(Date().timeIntervalSince(start) * 1000)
                lastError = .unknown(source: sourceName, detail: error.localizedDescription)
                await DiagnosticsStore.shared.recordRequest(
                    source: sourceName,
                    urlPath: url.path,
                    statusCode: nil,
                    latencyMs: latencyMs,
                    success: false,
                    errorDetail: error.localizedDescription
                )
                throw lastError
            }
        }
        throw lastError
    }

    public func head(url: URL, sourceName: String) async throws -> RawResponse {
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.setValue(StormConstants.userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw StormScopeError.unknown(source: sourceName, detail: "Non-HTTP HEAD response")
        }
        return RawResponse(data: data, statusCode: http.statusCode, headers: http.allHeaderFields)
    }

    private func throttleIfNeeded(host: String) async {
        let now = Date()
        if let last = lastHostRequestTime[host] {
            let elapsed = now.timeIntervalSince(last)
            if elapsed < minHostInterval {
                let wait = minHostInterval - elapsed
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
        }
        lastHostRequestTime[host] = Date()
    }
}
