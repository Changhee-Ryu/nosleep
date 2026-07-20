import ApplicationServices
import Foundation

struct CommandResult: Sendable {
    let output: String
    let errorOutput: String
    let status: Int32
}

enum AppServiceError: LocalizedError {
    case commandFailed(String)
    case accessibilityPermissionRequired

    var errorDescription: String? {
        switch self {
        case .commandFailed(let message): message
        case .accessibilityPermissionRequired:
            "화면을 잠그려면 손쉬운 사용 권한이 필요합니다. 권한을 허용한 뒤 앱으로 돌아오세요."
        }
    }
}

enum CommandRunner {
    static func run(_ executable: String, _ arguments: [String]) async throws -> CommandResult {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            let standardOutput = Pipe()
            let standardError = Pipe()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.standardOutput = standardOutput
            process.standardError = standardError
            try process.run()
            process.waitUntilExit()

            let output = String(decoding: standardOutput.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let error = String(decoding: standardError.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return CommandResult(output: output, errorOutput: error, status: process.terminationStatus)
        }.value
    }

    static func runPrivileged(_ commands: [String]) async throws {
        let shellCommand = commands.joined(separator: " && ")
        let escaped = shellCommand
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(escaped)\" with administrator privileges"
        let result = try await run("/usr/bin/osascript", ["-e", script])
        guard result.status == 0 else {
            let detail = result.errorOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            throw AppServiceError.commandFailed(detail.isEmpty ? "관리자 명령이 취소되었거나 실패했습니다." : detail)
        }
    }
}

enum PowerSettingsParser {
    static func batterySleepState(from output: String) -> BatterySleepState {
        var inBatterySection = false
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let globalFields = line.split(whereSeparator: { $0.isWhitespace })
            if globalFields.count >= 2, globalFields[0] == "SleepDisabled" {
                return globalFields[1] == "1" ? .disabled : .enabled
            }
            if line.hasSuffix("Power:") {
                inBatterySection = line.localizedCaseInsensitiveContains("battery")
                continue
            }
            guard inBatterySection else { continue }
            let fields = line.split(whereSeparator: { $0.isWhitespace })
            guard fields.count >= 2, fields[0] == "disablesleep" else { continue }
            return fields[1] == "1" ? .disabled : .enabled
        }
        return .unknown
    }
}

enum PowerSettingsService {
    static func readSettings() async throws -> String {
        let result = try await CommandRunner.run("/usr/bin/pmset", ["-g"])
        guard result.status == 0 else {
            throw AppServiceError.commandFailed(result.errorOutput)
        }
        return result.output
    }

    static func setBatterySleepDisabled(_ disabled: Bool) async throws {
        try await CommandRunner.runPrivileged([
            "/usr/bin/pmset -b disablesleep \(disabled ? 1 : 0)"
        ])
    }
}

enum WakeAssertionParser {
    static func hasIdleSleepAssertion(in output: String, processID: Int32) -> Bool {
        let processMarker = "pid \(processID)(caffeinate)"
        return output.components(separatedBy: .newlines).contains { line in
            line.contains(processMarker) && line.contains("PreventUserIdleSystemSleep")
        }
    }
}

@MainActor
final class WakeController {
    private var process: Process?
    var isRunning: Bool { process?.isRunning == true }

    func start() throws {
        guard !isRunning else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        process.arguments = ["-i"]
        try process.run()
        self.process = process
    }

    func stop() {
        guard let process else { return }
        if process.isRunning { process.terminate() }
        self.process = nil
    }

    func hasActiveAssertion() async -> Bool {
        guard let process, process.isRunning else { return false }
        guard let result = try? await CommandRunner.run("/usr/bin/pmset", ["-g", "assertions"]),
              result.status == 0 else { return false }
        return WakeAssertionParser.hasIdleSleepAssertion(
            in: result.output,
            processID: process.processIdentifier
        )
    }

    deinit {
        if process?.isRunning == true { process?.terminate() }
    }
}

enum ScreenLockService {
    static var isAuthorized: Bool { AXIsProcessTrusted() }

    static func requestAuthorization() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    static func lock() throws {
        guard isAuthorized else {
            requestAuthorization()
            throw AppServiceError.accessibilityPermissionRequired
        }
        let flags: CGEventFlags = [.maskCommand, .maskControl]
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: 12, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: 12, keyDown: false) else {
            throw AppServiceError.commandFailed("화면 잠금 키 이벤트를 만들 수 없습니다.")
        }
        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}

enum SystemInfo {
    static let architecture: String = {
        var info = utsname()
        uname(&info)
        return withUnsafePointer(to: &info.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }()
}
