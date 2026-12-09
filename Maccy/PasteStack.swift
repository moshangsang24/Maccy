import AppKit
import Sauce

@Observable
class PasteStack: Identifiable, Hashable {
  let id = UUID()
  var items: [HistoryItemDecorator]
  private var listener: Any?

  init(items: [HistoryItemDecorator]) {
    self.items = items
  }

  static func canObservePaste() -> Bool {
    if AXIsProcessTrusted() || CGPreflightListenEventAccess() || CGRequestListenEventAccess() { return true }
    let alert = NSAlert()
    alert.messageText = NSLocalizedString("Allow Maccy to detect paste shortcuts", comment: "")
    alert.informativeText = NSLocalizedString("Enable Maccy in System Settings → Privacy & Security → Input Monitoring, then reopen Maccy.", comment: "")
    alert.runModal()
    return false
  }

  func observePaste(_ advance: @escaping @MainActor () -> Void) {
    var pressedKey: UInt16?
    listener = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
      let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad, .function])
      if event.type == .keyDown {
        let key = KeyboardLayout.current.commandSwitchesToQWERTY && flags.contains(.command)
          ? Key(QWERTYKeyCode: Int(event.keyCode)) : Sauce.shared.key(for: Int(event.keyCode))
        if flags == KeyChord.pasteKeyModifiers && key == KeyChord.pasteKey {
          pressedKey = event.keyCode
        }
      } else if event.keyCode == pressedKey {
        pressedKey = nil
        advance()
      }
    }
  }

  func stopObserving() {
    if let listener { NSEvent.removeMonitor(listener) }
    listener = nil
  }

  static func == (lhs: PasteStack, rhs: PasteStack) -> Bool { lhs.id == rhs.id }

  func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
