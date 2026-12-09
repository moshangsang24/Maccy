import AppKit
import OSLog
import Sauce

@Observable
class PasteStack: Identifiable, Hashable {
  let id = UUID()
  var items: [HistoryItemDecorator]
  private var tap: CFMachPort?
  private var pressedPasteKey: CGKeyCode?
  var onPaste: (() -> Void)?

  private let logger = Logger(subsystem: "org.p0deje.Maccy", category: "SequentialPaste")

  init(items: [HistoryItemDecorator]) {
    self.items = items
  }

  static func showMonitoringAlert() {
    let alert = NSAlert()
    alert.messageText = NSLocalizedString("Allow Maccy to detect paste shortcuts", comment: "")
    alert.informativeText = NSLocalizedString("Enable Maccy in System Settings → Privacy & Security → Input Monitoring, then reopen Maccy.", comment: "")
    alert.runModal()
  }

  func observePaste() -> Bool {
    let events: CGEventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
    // Register on the main run loop so handling a release and changing the clipboard stay ordered.
    guard let tap = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
      eventsOfInterest: events, callback: { _, type, event, context in
        if let context {
          let stack = Unmanaged<PasteStack>.fromOpaque(context).takeUnretainedValue()
          let code = CGKeyCode(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
          let flags = event.flags.rawValue
          MainActor.assumeIsolated {
            stack.receive(type: type, keyCode: code, flags: flags)
          }
        }
        return Unmanaged.passUnretained(event)
      }, userInfo: Unmanaged.passUnretained(self).toOpaque()
    ) else {
      logger.notice("Could not start paste shortcut observation")
      if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
      return false
    }
    self.tap = tap
    let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    logger.info("Started paste shortcut observation")
    return true
  }

  func receive(type: CGEventType, keyCode: CGKeyCode, flags: UInt64) {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      pressedPasteKey = nil
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      return
    }
    if type == .keyUp {
      guard keyCode == pressedPasteKey else { return }
      pressedPasteKey = nil
      logger.info("Received paste shortcut release")
      onPaste?()
      return
    }
    let modifiers = NSEvent.ModifierFlags(rawValue: UInt(flags)).intersection(.deviceIndependentFlagsMask)
      .subtracting([.capsLock, .numericPad, .function])
    guard type == .keyDown, modifiers == KeyChord.pasteKeyModifiers else { return }
    let key = KeyChord.pasteKey
    let pasteCode = KeyboardLayout.current.commandSwitchesToQWERTY && modifiers.contains(.command)
      ? key.QWERTYKeyCode : Sauce.shared.keyCode(for: key)
    if keyCode == pasteCode { pressedPasteKey = keyCode }
  }

  func stopObserving() {
    if let tap { CFMachPortInvalidate(tap) }
    tap = nil
    onPaste = nil
    pressedPasteKey = nil
  }

  static func == (lhs: PasteStack, rhs: PasteStack) -> Bool { lhs.id == rhs.id }

  func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
