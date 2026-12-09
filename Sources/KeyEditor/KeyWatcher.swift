import AppKit
import KeyEditorCore

/// Watches the keyboard for a modifier key tapped on its own.
///
/// An event tap (public API, covered by the Accessibility permission) sees key events from every
/// app. This one only looks at modifier keys going down and up and at the fact that some other
/// key, click or scroll happened. It never changes or swallows an event and never records what
/// is typed.
@MainActor
final class KeyWatcher {
    var onTap: ((ModifierKey) -> Void)?
    var maxTapDuration: Double {
        get { detector.maxDuration }
        set { detector.maxDuration = newValue }
    }
    private var detector = TapDetector()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    /// Returns false when macOS refuses the tap, which means the permission is missing.
    func start() -> Bool {
        guard tap == nil else { return true }
        let types: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            if let refcon {
                let input = TapInput(type: type, event: event)
                MainActor.assumeIsolated {
                    Unmanaged<KeyWatcher>.fromOpaque(refcon).takeUnretainedValue().handle(input)
                }
            }
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            Log.write("event tap could not be created")
            return false
        }
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        tap = port
        runLoopSource = source
        detector.interrupt()
        Log.write("watching the keyboard")
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
        CFMachPortInvalidate(tap)
        self.tap = nil
        runLoopSource = nil
        detector.interrupt()
        Log.write("stopped watching the keyboard")
    }

    /// macOS switches off a tap that answered too slowly; turn it back on.
    func ensureEnabled() {
        guard let tap, !CGEvent.tapIsEnabled(tap: tap) else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        Log.write("event tap was off; turned it back on")
    }

    private func handle(_ input: TapInput) {
        guard !input.isOurs else { return }
        switch CGEventType(rawValue: input.type) {
        case .tapDisabledByTimeout?, .tapDisabledByUserInput?:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            detector.interrupt()
            Log.write("event tap was switched off by macOS; turned it back on")
        case .flagsChanged?:
            let now = ProcessInfo.processInfo.systemUptime
            if let key = detector.modifierChanged(keyCode: input.keyCode, flags: input.flags, at: now) {
                onTap?(key)
            }
        case .scrollWheel?:
            // Momentum scrolling carries on after the fingers lift; only a scroll being made counts.
            if !input.isMomentum { detector.interrupt() }
        default:
            detector.interrupt() // another key or a click: the modifier is used for something else
        }
    }
}

/// The parts of an event the watcher needs, copied out inside the callback.
private struct TapInput: Sendable {
    let type: UInt32
    let keyCode: UInt16
    let flags: UInt64
    let isOurs: Bool
    let isMomentum: Bool

    init(type: CGEventType, event: CGEvent) {
        self.type = type.rawValue
        keyCode = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
        flags = event.flags.rawValue
        isOurs = event.getIntegerValueField(.eventSourceUserData) == EventMarker.value
        isMomentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase) != 0
    }
}
