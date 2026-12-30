import Foundation

/// Structured error model for networking, decoding, persistence, location, and API limits.
public enum StormScopeError: LocalizedError, Sendable, Equatable {
    case offline
    case invalidURL(String)
    case httpStatus(code: Int, source: String, message: String?)
    case rateLimited(source: String, retryAfterSeconds: TimeInterval?)
    case decodingFailed(source: String, detail: String)
    case emptyResponse(source: String)
    case locationUnavailable(String)
    case cacheMiss(String)
    case timeout(source: String)
    case unknown(source: String, detail: String)

    public var errorDescription: String? {
        switch self {
        case .offline:
            return "No internet connection. Showing cached or offline reference data."
        case .invalidURL(let raw):
            return "Invalid endpoint URL: \(raw)"
        case .httpStatus(let code, let source, let message):
            if let message, !message.isEmpty {
                return "\(source) returned HTTP \(code): \(message)"
            }
            return "\(source) returned HTTP \(code)."
        case .rateLimited(let source, let retry):
            if let retry {
                return "\(source) rate limit reached. Retry in \(Int(retry))s."
            }
            return "\(source) rate limit reached. Please retry shortly."
        case .decodingFailed(let source, let detail):
            return "Could not parse data from \(source): \(detail)"
        case .emptyResponse(let source):
            return "\(source) returned no data for this request."
        case .locationUnavailable(let detail):
            return "Location unavailable: \(detail)"
        case .cacheMiss(let key):
            return "No cached entry found for \(key)."
        case .timeout(let source):
            return "Request to \(source) timed out."
        case .unknown(let source, let detail):
            return "\(source) error: \(detail)"
        }
    }

    public var recoverySuggestion: String? {
        switch self {
        case .offline:
            return "Cached weather, saved locations, observations, calculators, and the reference library remain available offline."
        case .rateLimited:
            return "Wait briefly before refreshing; StormScope automatically caches responses to reduce API load."
        case .httpStatus(let code, _, _) where code >= 500:
            return "The public agency server appears temporarily unavailable. Cached data will remain displayed."
        case .locationUnavailable:
            return "Grant Location permission in Settings or select a saved Southeast Michigan location manually."
        case .timeout:
            return "Check connectivity and tap Refresh."
        default:
            return "Tap Refresh to try again, or inspect Data & System Center for service health."
        }
    }

    public var isRetryable: Bool {
        switch self {
        case .timeout: return true
        case .httpStatus(let code, _, _): return code == 429 || (500...599).contains(code)
        case .rateLimited: return true
        default: return false
        }
    }

    public var sourceName: String {
        switch self {
        case .offline: return "Network"
        case .invalidURL: return "Configuration"
        case .httpStatus(_, let s, _): return s
        case .rateLimited(let s, _): return s
        case .decodingFailed(let s, _): return s
        case .emptyResponse(let s): return s
        case .locationUnavailable: return "CoreLocation"
        case .cacheMiss: return "Cache"
        case .timeout(let s): return s
        case .unknown(let s, _): return s
        }
    }
}
