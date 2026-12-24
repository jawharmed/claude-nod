import IOKit.pwr_mgt

/// Keeps the Mac awake while a server runs. The display can still turn off, and closing
/// the lid still puts the Mac to sleep.
@MainActor
final class SleepGuard {
    private var assertion: IOPMAssertionID?

    func setActive(_ isActive: Bool) {
        if isActive, assertion == nil {
            var identifier = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertPreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Remote Control is running" as CFString,
                &identifier)
            if result == kIOReturnSuccess { assertion = identifier }
        } else if !isActive, let current = assertion {
            IOPMAssertionRelease(current)
            assertion = nil
        }
    }
}
