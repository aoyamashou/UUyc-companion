import Foundation

// 不访问真实 UU 或显示器，只替代 monitor 默认依赖。
enum UUReader {
    static var isTrusted: Bool { false }
    static func readControllers() -> [String]? { nil }
}
enum Log { static func info(_ message: String) {} }

@main struct MonitorTests {
    static func main() {
        let lock = NSLock()
        var reads = 0
        var overlay = true
        var connects = 0
        var disconnects = 0
        var pulses = 0
        let monitor = UUMonitor(trusted: { true }, readControllers: {
            lock.lock(); reads += 1; lock.unlock()
            Thread.sleep(forTimeInterval: 3)
            return ["stale controller"]
        }, hasOverlay: { overlay })
        monitor.onConnect = { connects += 1 }
        monitor.onDisconnect = { disconnects += 1 }
        monitor.start()
        let heartbeat = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in pulses += 1 }
        RunLoop.main.run(until: Date().addingTimeInterval(0.7))
        precondition(connects == 1, "覆盖窗口检测不能等待 AX 返回")
        overlay = false
        RunLoop.main.run(until: Date().addingTimeInterval(1.9))
        precondition(disconnects == 1, "AX 阻塞时仍应按覆盖窗口缺席触发断开")
        lock.lock(); let count = reads; lock.unlock()
        precondition(count == 1, "AX 读取不能堆积或并发")
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        precondition(connects == 1, "过期的 AX 结果不能重新触发连接")
        precondition(pulses >= 30, "AX 读取不能阻塞主线程")
        heartbeat.invalidate()
        print("PASS: blocked AX keeps main thread responsive; no overlapping reads; overlay disconnect; stale result rejected")
        testReconnectKeepsDisplay()
    }

    static func testReconnectKeepsDisplay() {
        var overlay = true
        var connects = 0
        var disconnects = 0
        var waitingChanges: [Bool] = []
        let monitor = UUMonitor(trusted: { false }, hasOverlay: { overlay })
        monitor.shouldRetainVirtualDisplay = { true }
        monitor.onConnect = { connects += 1 }
        monitor.onDisconnect = { disconnects += 1 }
        monitor.onReconnectStateChange = { [weak monitor] in
            if let monitor { waitingChanges.append(monitor.waitingForReconnect) }
        }
        monitor.start()
        overlay = false
        RunLoop.main.run(until: Date().addingTimeInterval(2.3))
        precondition(waitingChanges == [true] && monitor.connected && disconnects == 0)
        overlay = true
        RunLoop.main.run(until: Date().addingTimeInterval(0.7))
        precondition(waitingChanges == [true, false] && monitor.connected)
        precondition(connects == 1 && disconnects == 0, "同次会话重连不应再次建屏或恢复物理屏")
        print("PASS: reconnecting keeps the existing display without invoking connect or disconnect callbacks")
    }
}
