import Foundation
@main struct ConnectionTests {
 static func main() {
  let t = Date(timeIntervalSince1970: 100)
  var s = UUConnectionState()
  precondition(s.update(overlay: false, controllers: [], now: t) == nil)
  precondition(s.update(overlay: false, controllers: ["OPPO Find N2"], now: t) == .connected)
  precondition(s.update(overlay: false, controllers: ["OPPO Find N2"], now: t.addingTimeInterval(1)) == nil)
  precondition(s.update(overlay: false, controllers: [], now: t.addingTimeInterval(2)) == nil)
  precondition(s.update(overlay: false, controllers: [], now: t.addingTimeInterval(2.6)) == .disconnected)
  precondition(s.update(overlay: true, controllers: nil, now: t.addingTimeInterval(3)) == .connected)
  precondition(s.update(overlay: true, controllers: ["iPhone 17"], now: t.addingTimeInterval(3.5)) == .controllerChanged)
  precondition(s.update(overlay: true, controllers: ["OPPO Find N2"], now: t.addingTimeInterval(4)) == .controllerChanged)
  precondition(s.update(overlay: false, controllers: nil, now: t.addingTimeInterval(5)) == nil)
  precondition(s.update(overlay: false, controllers: nil, now: t.addingTimeInterval(5.6)) == .disconnected)
  precondition(s.update(overlay: false, controllers: nil, now: t.addingTimeInterval(7)) == nil)
  // 权限缺失/主窗口关闭：仅覆盖窗口仍能确认连接。
  var fallback = UUConnectionState()
  precondition(fallback.update(overlay: false, controllers: nil, now: t) == nil)
  precondition(fallback.update(overlay: true, controllers: nil, now: t) == .connected)
  precondition(fallback.update(overlay: false, controllers: nil, now: t.addingTimeInterval(1.5)) == nil)
  precondition(fallback.update(overlay: false, controllers: nil, now: t.addingTimeInterval(1.51)) == .disconnected)
  precondition(fallback.update(overlay: false, controllers: ["OPPO Find N2"], now: t.addingTimeInterval(2)) == .connected)
  // 明确无人控制的表格不应单独触发；覆盖窗口存在时仍保留旧路径。
  var idle = UUConnectionState()
  for i in 0..<1000 {
   precondition(idle.update(overlay: false, controllers: [], now: t.addingTimeInterval(Double(i))) == nil)
  }
  precondition(idle.update(overlay: true, controllers: [], now: t.addingTimeInterval(1000)) == .connected)
  print("PASS: Android without overlay, unchanged session, debounce, delayed name, device switch, disconnect")
  testReconnectGrace(now: t)
 }

 static func testReconnectGrace(now: Date) {
  var session = UUConnectionState()
  let iPad = "APPLE:iPad17,4"
  func update(_ elapsed: TimeInterval, controllers: [String]? = nil, overlay: Bool = false,
              retainingVirtualDisplay: Bool = true) -> UUConnectionState.Event? {
   session.update(overlay: overlay, controllers: controllers, retainingVirtualDisplay: retainingVirtualDisplay,
                  now: now.addingTimeInterval(elapsed))
  }

  precondition(update(0, controllers: [iPad], overlay: true) == .connected)
  precondition(update(1) == nil, "切屏造成的短暂空档沿用原防抖")
  precondition(update(2, controllers: []) == .waitingForReconnect)
  precondition(update(9) == nil && session.connected && session.waitingForReconnect)
  precondition(update(10, controllers: [iPad]) == .reconnected, "同一 iPad 回来时不结束原会话")
  precondition(update(12) == .waitingForReconnect)
  precondition(update(19, overlay: true) == .reconnected, "控制端表格暂不可读时覆盖窗口也能取消撤屏")
  precondition(update(21) == .waitingForReconnect)
  precondition(update(22, controllers: ["iPhone 16 Pro"]) == .controllerChanged && !session.waitingForReconnect)
  precondition(update(24) == .waitingForReconnect)
  precondition(update(36.9) == nil && session.connected)
  precondition(update(37.1) == .disconnected && !session.connected && !session.waitingForReconnect)
  precondition(update(38, controllers: [iPad]) == .connected, "超时恢复后应识别下一次会话")
  precondition(update(40) == .waitingForReconnect)
  precondition(update(41, retainingVirtualDisplay: false) == .disconnected, "手动撤屏后恢复原断开时间")
  print("PASS: brief iPad disconnects keep the session; confirmed timeout and controller changes still take effect")
 }
}
