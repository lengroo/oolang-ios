import Foundation
import Network

/// Whether the phone is on Wi-Fi right now, so the "仅 Wi-Fi 加载大图" setting can mean something.
///
/// The first path update arrives a moment after start, so before it lands this reports Wi-Fi and
/// nothing is held back. Updates land on the main queue, which is where the views read them.
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    @Published private(set) var isOnWiFi = true
    @Published private(set) var isConnected = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "oolong.network.monitor")

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            let wifi = path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet)
            DispatchQueue.main.async {
                self?.isConnected = connected
                self?.isOnWiFi = wifi
            }
        }
        monitor.start(queue: queue)
    }
}
