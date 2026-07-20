import Combine
import Foundation

enum BatterySleepState: Equatable {
    case enabled
    case disabled
    case unknown

    var title: String {
        switch self {
        case .enabled: "잠자기 허용 중"
        case .disabled: "잠자기 차단 적용됨"
        case .unknown: "적용 상태 확인 실패"
        }
    }
}

enum IdleSleepState: Equatable {
    case inactive
    case checking
    case active
    case failed

    var title: String {
        switch self {
        case .inactive: "잠자기 허용 중"
        case .checking: "적용 여부 확인 중"
        case .active: "차단 적용됨"
        case .failed: "차단 적용 실패"
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var preventsIdleSleep = false
    @Published var idleSleepState: IdleSleepState = .inactive
    @Published var batterySleepState: BatterySleepState = .unknown
    @Published var isChangingPowerSetting = false
    @Published var accessibilityGranted = ScreenLockService.isAuthorized
    @Published var alertMessage: String?

    let architecture = SystemInfo.architecture
    private let wakeController = WakeController()

    var menuBarIconName: String {
        idleSleepState == .active || batterySleepState == .disabled
            ? "moon.fill"
            : "moon.zzz"
    }

    func refresh() async {
        await refreshPowerSetting()
        accessibilityGranted = ScreenLockService.isAuthorized
        if wakeController.isRunning {
            await verifyIdleSleepAssertion()
        }
    }

    func setIdleSleepPrevention(_ enabled: Bool) {
        if !enabled {
            wakeController.stop()
            preventsIdleSleep = false
            idleSleepState = .inactive
            return
        }

        do {
            try wakeController.start()
            preventsIdleSleep = true
            idleSleepState = .checking
            Task { await verifyIdleSleepAssertion() }
        } catch {
            preventsIdleSleep = false
            idleSleepState = .failed
            show(error)
        }
    }

    func verifyIdleSleepAssertion() async {
        guard wakeController.isRunning else {
            preventsIdleSleep = false
            idleSleepState = .inactive
            return
        }

        let confirmed = await wakeController.hasActiveAssertion()
        if confirmed {
            preventsIdleSleep = true
            idleSleepState = .active
        } else {
            wakeController.stop()
            preventsIdleSleep = false
            idleSleepState = .failed
            alertMessage = "caffeinate는 실행됐지만 macOS의 유휴 잠자기 차단 assertion을 확인하지 못했습니다."
        }
    }

    func setBatterySleepDisabled(_ disabled: Bool) async {
        isChangingPowerSetting = true
        defer { isChangingPowerSetting = false }
        do {
            try await PowerSettingsService.setBatterySleepDisabled(disabled)
            await refreshPowerSetting()
            let expectedState: BatterySleepState = disabled ? .disabled : .enabled
            if batterySleepState != expectedState {
                alertMessage = "명령은 실행됐지만 macOS에서 변경된 잠자기 상태를 확인하지 못했습니다."
            }
        } catch {
            show(error)
        }
    }

    func refreshPowerSetting() async {
        do {
            let output = try await PowerSettingsService.readSettings()
            batterySleepState = PowerSettingsParser.batterySleepState(from: output)
        } catch {
            batterySleepState = .unknown
        }
    }

    func requestAccessibility() {
        ScreenLockService.requestAuthorization()
        accessibilityGranted = ScreenLockService.isAuthorized
    }

    func refreshAccessibilityStatus() {
        accessibilityGranted = ScreenLockService.isAuthorized
    }

    func lockScreen() {
        do {
            try ScreenLockService.lock()
        } catch {
            show(error)
        }
    }

    private func show(_ error: Error) {
        alertMessage = error.localizedDescription
    }
}
