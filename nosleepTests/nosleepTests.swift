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

    @Test func encodesFanRPMAsFPE2() {
        #expect(FanToolService.encodeFPE2(rpm: 2_000) == "1f40")
        #expect(FanToolService.encodeFPE2(rpm: 5_500) == "55f0")
    }
}
