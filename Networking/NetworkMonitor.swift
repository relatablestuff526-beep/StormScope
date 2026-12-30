import Foundation
import Network
import Observation

/// Tracks live network reachability and interface constraints via NWPathMonitor.
@Observable
public final class NetworkMonitor: @unchecked Sendable {
    public static let shared = NetworkMonitor()

    public private(set) var isConnected: Bool = true
    public private(set) var connectionType: String = "Unknown"
    public private(set) var isExpensive: Bool = false
    public private(set) var isConstrained: Bool = false

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.stormscope.networkmonitor", qos: .utility)

    public init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let connected = path.status == .satisfied
            let type: String
            if path.usesInterfaceType(.wifi) {
                type = "Wi-Fi"
            } else if path.usesInterfaceType(.cellular) {
                type = "Cellular"
            } else if path.usesInterfaceType(.wiredEthernet) {
                type = "Ethernet"
            } else if connected {
                type = "Other"
            } else {
                type = "Offline"
            }
            Task { @MainActor in
                self.isConnected = connected
                self.connectionType = type
                self.isExpensive = path.isExpensive
                self.isConstrained = path.isConstrained
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
