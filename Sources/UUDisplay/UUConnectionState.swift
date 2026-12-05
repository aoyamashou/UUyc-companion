import Foundation

/// 合并覆盖窗口与 UU 被控设备表格，在短暂掉线时保留已适配的屏幕。
struct UUConnectionState {
    enum Event: Equatable { case connected, controllerChanged, waitingForReconnect, reconnected, disconnected }

    static let reconnectGrace: TimeInterval = 15
    private(set) var connected = false
    private(set) var waitingForReconnect = false
    private var lastSeen = Date.distantPast
    private var controller: String?
    private let debounce: TimeInterval = 1.5

    mutating func update(overlay: Bool, controllers: [String]?, retainingVirtualDisplay: Bool = false, now: Date) -> Event? {
        let name = controllers?.first
        if overlay || name != nil {
            lastSeen = now
            let wasWaiting = waitingForReconnect
            waitingForReconnect = false
            if !connected {
                connected = true
                controller = name
                return .connected
            }
            if let name, name != controller {
                controller = name
                return .controllerChanged
            }
            return wasWaiting ? .reconnected : nil
        }

        guard connected else { return nil }
        let missingFor = now.timeIntervalSince(lastSeen)
        let limit = retainingVirtualDisplay ? Self.reconnectGrace : debounce
        if missingFor > limit {
            connected = false
            controller = nil
            waitingForReconnect = false
            return .disconnected
        }
        if retainingVirtualDisplay, missingFor > debounce, !waitingForReconnect {
            waitingForReconnect = true
            return .waitingForReconnect
        }
        return nil
    }
}
