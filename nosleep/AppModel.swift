import AppKit
import Combine
import Foundation

enum BatterySleepState: Equatable {
    case enabled
    case disabled
    case unknown

    var title: String {
        switch self {
        case .enabled: "허용됨"
        case .disabled: "차단됨"
        case .unknown: "확인 필요"
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var preventsIdleSleep = false
    @Published var batterySleepState: BatterySleepState = .unknown
    @Published var isChangingPowerSetting = false
    @Published var accessibilityGranted = ScreenLockService.isAuthorized
    @Published var fanToolPath = FanToolService.detectedToolPath ?? ""
    @Published var targetFanRPM = 2_400.0
    @Published var fanCount = 0
    @Published var fanStatus = "제어 도구를 찾지 못함"
    @Published var isChangingFan = false
    @Published var showsFanRiskConfirmation = false
    @Published var alertMessage: String?

    let architecture = SystemInfo.architecture
    private let wakeController = WakeController()
    private let defaults = UserDefaults.standard

    var hasFanTool: Bool {
        FileManager.default.isExecutableFile(atPath: fanToolPath)
    }

    var isAppleSilicon: Bool { architecture == "arm64" }

    var usesFixedFanMode: Bool {
        hasFanTool && FanToolService(executablePath: fanToolPath).toolKind == .appleSiliconHelper
    }

    init() {
        if let savedPath = defaults.string(forKey: "fanToolPath"),
           FileManager.default.isExecutableFile(atPath: savedPath) {
            fanToolPath = savedPath
        }
    }

    func refresh() async {
        do {
            let output = try await PowerSettingsService.readSettings()
            batterySleepState = PowerSettingsParser.batterySleepState(from: output)
        } catch {
            batterySleepState = .unknown
        }
        accessibilityGranted = ScreenLockService.isAuthorized
        await refreshFanStatus()
    }

    func setIdleSleepPrevention(_ enabled: Bool) {
        do {
            if enabled {
                try wakeController.start()
            } else {
                wakeController.stop()
            }
            preventsIdleSleep = wakeController.isRunning
        } catch {
            preventsIdleSleep = false
            show(error)
        }
    }

    func setBatterySleepDisabled(_ disabled: Bool) async {
        isChangingPowerSetting = true
        defer { isChangingPowerSetting = false }
        do {
            try await PowerSettingsService.setBatterySleepDisabled(disabled)
            let output = try await PowerSettingsService.readSettings()
            batterySleepState = PowerSettingsParser.batterySleepState(from: output)
        } catch {
            show(error)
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

    func chooseFanTool() {
        let panel = NSOpenPanel()
        panel.title = "smc 실행 파일 선택"
        panel.message = "호환되는 smc 명령줄 도구를 선택하세요."
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            guard FileManager.default.isExecutableFile(atPath: url.path) else {
                alertMessage = "선택한 파일은 실행할 수 없습니다."
                return
            }
            fanToolPath = url.path
            defaults.set(url.path, forKey: "fanToolPath")
            Task { await refreshFanStatus() }
        }
    }

    func refreshFanStatus() async {
        guard hasFanTool else {
            fanCount = 0
            fanStatus = isAppleSilicon
                ? "Apple Silicon은 호환되는 외부 SMC 도구가 필요함"
                : "호환되는 smc 명령줄 도구를 선택하세요"
            return
        }
        do {
            let service = FanToolService(executablePath: fanToolPath)
            let snapshot = try await service.readSnapshot()
            fanCount = snapshot.fanCount
            fanStatus = snapshot.summary
            storeBaselinesIfNeeded(snapshot.baselineKeys)
        } catch {
            fanCount = 0
            fanStatus = "도구 확인 실패: \(error.localizedDescription)"
        }
    }

    func applyFanMinimum() async {
        guard hasFanTool else {
            alertMessage = "먼저 호환되는 smc 실행 파일을 선택하세요."
            return
        }
        isChangingFan = true
        defer { isChangingFan = false }
        do {
            let service = FanToolService(executablePath: fanToolPath)
            let snapshot = try await service.readSnapshot()
            storeBaselinesIfNeeded(snapshot.baselineKeys)
            try await service.setMinimumRPM(Int(targetFanRPM.rounded()), fanCount: max(snapshot.fanCount, 1))
            await refreshFanStatus()
        } catch {
            show(error)
        }
    }

    func restoreFanBaselines() async {
        guard hasFanTool else {
            alertMessage = "먼저 호환되는 smc 실행 파일을 선택하세요."
            return
        }
        let service = FanToolService(executablePath: fanToolPath)
        let baselines = loadBaselines()
        guard service.toolKind == .appleSiliconHelper || !baselines.isEmpty else {
            alertMessage = "저장된 원래 팬 설정이 없습니다. 먼저 상태를 새로고침하세요."
            return
        }
        isChangingFan = true
        defer { isChangingFan = false }
        do {
            if service.toolKind == .appleSiliconHelper {
                try await service.restoreAutomatic(fanCount: max(fanCount, 1))
            } else {
                try await service.restoreMinimums(baselines)
            }
            await refreshFanStatus()
        } catch {
            show(error)
        }
    }

    private func storeBaselinesIfNeeded(_ values: [String: String]) {
        guard defaults.dictionary(forKey: "fanBaselineKeys") == nil, !values.isEmpty else { return }
        defaults.set(values, forKey: "fanBaselineKeys")
    }

    private func loadBaselines() -> [String: String] {
        defaults.dictionary(forKey: "fanBaselineKeys") as? [String: String] ?? [:]
    }

    private func show(_ error: Error) {
        alertMessage = error.localizedDescription
    }
}
