import Testing
@testable import nosleep

struct NoSleepTests {
    @Test func parsesDisabledBatterySleep() {
        let output = """
        Battery Power:
         lidwake              1
         disablesleep         1
        AC Power:
         disablesleep         0
        """

        #expect(PowerSettingsParser.batterySleepState(from: output) == .disabled)
    }

    @Test func parsesGlobalSleepDisabledState() {
        let output = """
        System-wide power settings:
         SleepDisabled        1
        AC Power:
         sleep                0
        """

        #expect(PowerSettingsParser.batterySleepState(from: output) == .disabled)
    }

    @Test func parsesEnabledBatterySleep() {
        let output = """
        Battery Power:
         disablesleep         0
        """

        #expect(PowerSettingsParser.batterySleepState(from: output) == .enabled)
    }

    @Test func doesNotUseACValueAsBatteryValue() {
        let output = """
        AC Power:
         disablesleep         1
        """

        #expect(PowerSettingsParser.batterySleepState(from: output) == .unknown)
    }

    @Test func findsOwnedCaffeinateAssertion() {
        let output = """
        Listed by owning process:
           pid 49845(caffeinate): [0x0015] PreventUserIdleSystemSleep named: "caffeinate command-line tool"
        """

        #expect(WakeAssertionParser.hasIdleSleepAssertion(in: output, processID: 49_845))
        #expect(!WakeAssertionParser.hasIdleSleepAssertion(in: output, processID: 123))
    }

    @Test func ignoresDisplayOnlyAssertion() {
        let output = """
        Listed by owning process:
           pid 53890(caffeinate): [0x0002] PreventUserIdleDisplaySleep named: "caffeinate command-line tool"
        """

        #expect(!WakeAssertionParser.hasIdleSleepAssertion(in: output, processID: 53_890))
    }
}
