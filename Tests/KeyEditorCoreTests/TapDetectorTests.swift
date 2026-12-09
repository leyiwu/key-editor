import Testing
@testable import KeyEditorCore

/// Flags as macOS sends them while `keys` are held: the shared bit plus the per-key bit.
private func held(_ keys: ModifierKey...) -> UInt64 {
    keys.reduce(0) { $0 | $1.flag | $1.deviceFlag }
}

@Suite struct TapDetectorTests {
    @Test func aQuickPressAndReleaseIsATap() {
        var detector = TapDetector(maxDuration: 0.5)
        #expect(detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 10) == nil)
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 10.1) == .leftShift)
    }

    @Test func everyKeyIsReportedAsItself() {
        for key in ModifierKey.allCases {
            var detector = TapDetector()
            _ = detector.modifierChanged(keyCode: key.keyCode, flags: held(key), at: 1)
            #expect(detector.modifierChanged(keyCode: key.keyCode, flags: 0, at: 1.1) == key)
        }
    }

    @Test func typingAnUppercaseLetterIsNotATap() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 1)
        detector.interrupt() // the A key
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 1.1) == nil)
    }

    @Test func holdingTooLongIsNotATap() {
        var detector = TapDetector(maxDuration: 0.5)
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 10)
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 10.6) == nil)
    }

    @Test func exactlyTheLimitStillCounts() {
        var detector = TapDetector(maxDuration: 0.5)
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 10)
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 10.5) == .leftShift)
    }

    @Test func shiftPressedWhileCommandIsHeldIsAChord() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 55, flags: held(.leftCommand), at: 1)
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftCommand, .leftShift), at: 1.1)
        #expect(detector.modifierChanged(keyCode: 56, flags: held(.leftCommand), at: 1.2) == nil)
        #expect(detector.modifierChanged(keyCode: 55, flags: 0, at: 1.3) == nil)
    }

    @Test func pressingAnotherModifierWhileHoldingCancels() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 1)
        _ = detector.modifierChanged(keyCode: 55, flags: held(.leftShift, .leftCommand), at: 1.05)
        _ = detector.modifierChanged(keyCode: 55, flags: held(.leftShift), at: 1.1)
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 1.2) == nil)
    }

    @Test func bothShiftKeysTogetherIsNotATap() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 1)
        _ = detector.modifierChanged(keyCode: 60, flags: held(.leftShift, .rightShift), at: 1.05)
        #expect(detector.modifierChanged(keyCode: 56, flags: held(.rightShift), at: 1.1) == nil)
        #expect(detector.modifierChanged(keyCode: 60, flags: 0, at: 1.15) == nil)
    }

    @Test func capsLockOrFnCancels() {
        for other: UInt16 in [57, 63] {
            var detector = TapDetector()
            _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 1)
            _ = detector.modifierChanged(keyCode: other, flags: held(.leftShift), at: 1.05)
            #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 1.1) == nil)
        }
    }

    @Test func capsLockBeingOnDoesNotBlockATap() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift) | ModifierFlags.capsLock, at: 1)
        #expect(detector.modifierChanged(keyCode: 56, flags: ModifierFlags.capsLock, at: 1.1) == .leftShift)
    }

    @Test func eventsWithOnlyTheSharedFlagStillWork() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 60, flags: ModifierFlags.shift, at: 1)
        #expect(detector.modifierChanged(keyCode: 60, flags: 0, at: 1.1) == .rightShift)
    }

    @Test func aTapAfterACancelledPressStillWorks() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 1)
        detector.interrupt()
        _ = detector.modifierChanged(keyCode: 56, flags: 0, at: 1.1)
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 2)
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 2.1) == .leftShift)
    }

    @Test func aClockGoingBackwardsIsNotATap() {
        var detector = TapDetector()
        _ = detector.modifierChanged(keyCode: 56, flags: held(.leftShift), at: 10)
        #expect(detector.modifierChanged(keyCode: 56, flags: 0, at: 9) == nil)
    }
}
