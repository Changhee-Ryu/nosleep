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
    case invalidFanSpeed
    case unsupportedFanTool(String)

    var errorDescription: String? {
        switch self {
        case .commandFailed(let message): message
        case .accessibilityPermissionRequired:
            "화면을 잠그려면 손쉬운 사용 권한이 필요합니다. 권한을 허용한 뒤 앱으로 돌아오세요."
        case .invalidFanSpeed: "팬 속도는 1,200~5,500 RPM 범위여야 합니다."
        case .unsupportedFanTool(let detail): "SMC 도구가 예상한 응답을 반환하지 않았습니다. \(detail)"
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

struct FanSnapshot: Sendable {
    let fanCount: Int
    let summary: String
    let baselineKeys: [String: String]
}

struct FanToolService: Sendable {
    enum ToolKind: Sendable {
        case classicSMC
        case appleSiliconHelper
    }

    static let candidatePaths = [
        "/opt/homebrew/bin/smcfan",
        "/usr/local/bin/smcfan",
        "/opt/homebrew/bin/smc",
        "/usr/local/bin/smc",
        "/usr/bin/smc"
    ]

    static var detectedToolPath: String? {
        candidatePaths.first(where: FileManager.default.isExecutableFile(atPath:))
    }

    let executablePath: String

    var toolKind: ToolKind {
        URL(fileURLWithPath: executablePath).lastPathComponent.lowercased() == "smcfan"
            ? .appleSiliconHelper
            : .classicSMC
    }

    func readSnapshot() async throws -> FanSnapshot {
        let arguments = toolKind == .appleSiliconHelper ? ["list"] : ["-f"]
        let result = try await CommandRunner.run(executablePath, arguments)
        guard result.status == 0 else {
            throw AppServiceError.commandFailed(result.errorOutput.isEmpty ? result.output : result.errorOutput)
        }
        let combined = result.output + "\n" + result.errorOutput
        let count = parseFanCount(combined)
        let baselines = toolKind == .classicSMC
            ? await readBaselineKeys(fanCount: max(count, 1))
            : [:]
        let oneLine = combined
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first(where: { !$0.isEmpty }) ?? "SMC 팬 도구 연결됨"
        return FanSnapshot(fanCount: count, summary: oneLine, baselineKeys: baselines)
    }

    func setMinimumRPM(_ rpm: Int, fanCount: Int) async throws {
        guard (1_200...5_500).contains(rpm) else { throw AppServiceError.invalidFanSpeed }
        if toolKind == .appleSiliconHelper {
            try await runAppleSiliconCommands(action: "set", value: String(rpm), fanCount: fanCount)
            return
        }
        let encoded = Self.encodeFPE2(rpm: rpm)
        let quotedPath = Self.shellQuote(executablePath)
        let commands = (0..<min(max(fanCount, 1), 4)).map { index in
            "\(quotedPath) -k F\(index)Mn -w \(encoded)"
        }
        try await CommandRunner.runPrivileged(commands)
    }

    func restoreMinimums(_ values: [String: String]) async throws {
        guard toolKind == .classicSMC else {
            throw AppServiceError.unsupportedFanTool("이 도구는 자동 모드 복원을 사용해야 합니다.")
        }
        let quotedPath = Self.shellQuote(executablePath)
        let commands = values.keys.sorted().compactMap { key -> String? in
            guard key.range(of: #"^F[0-3]Mn$"#, options: .regularExpression) != nil,
                  let value = values[key],
                  value.range(of: #"^[0-9a-fA-F]{4}$"#, options: .regularExpression) != nil else { return nil }
            return "\(quotedPath) -k \(key) -w \(value.lowercased())"
        }
        guard !commands.isEmpty else {
            throw AppServiceError.unsupportedFanTool("복원할 키 형식이 올바르지 않습니다.")
        }
        try await CommandRunner.runPrivileged(commands)
    }

    func restoreAutomatic(fanCount: Int) async throws {
        guard toolKind == .appleSiliconHelper else {
            throw AppServiceError.unsupportedFanTool("이 도구는 저장된 최소값 복원을 사용해야 합니다.")
        }
        try await runAppleSiliconCommands(action: "auto", value: nil, fanCount: fanCount)
    }

    static func encodeFPE2(rpm: Int) -> String {
        String(format: "%04x", min(max(rpm * 4, 0), 0xffff))
    }

    private func readBaselineKeys(fanCount: Int) async -> [String: String] {
        var values: [String: String] = [:]
        for index in 0..<min(max(fanCount, 1), 4) {
            let key = "F\(index)Mn"
            guard let result = try? await CommandRunner.run(executablePath, ["-k", key, "-r"]),
                  result.status == 0,
                  let bytes = parseSMCBytes(result.output + result.errorOutput) else { continue }
            values[key] = bytes
        }
        return values
    }

    private func parseFanCount(_ output: String) -> Int {
        let patterns = [#"(?i)(?:total\s+fans|fan\s+count)\D+([0-4])"#, #"(?i)([0-4])\s+fans?"#]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
                  let range = Range(match.range(at: 1), in: output) else { continue }
            return Int(output[range]) ?? 0
        }
        let fanIndexes = output.matches(of: /(?i)fan\s+([0-3])/).compactMap { Int($0.1) }
        if let highest = fanIndexes.max() { return highest + 1 }
        return output.localizedCaseInsensitiveContains("Fan 0") ? 1 : 0
    }

    private func parseSMCBytes(_ output: String) -> String? {
        let patterns = [#"(?i)bytes\s+([0-9a-f]{2})\s+([0-9a-f]{2})"#, #"(?i)\[([0-9a-f]{4})\]"#]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)) else { continue }
            if match.numberOfRanges == 3,
               let a = Range(match.range(at: 1), in: output),
               let b = Range(match.range(at: 2), in: output) {
                return String(output[a] + output[b]).lowercased()
            }
            if let range = Range(match.range(at: 1), in: output) {
                return String(output[range]).lowercased()
            }
        }
        return nil
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func runAppleSiliconCommands(action: String, value: String?, fanCount: Int) async throws {
        for index in 0..<min(max(fanCount, 1), 4) {
            var arguments = [action, String(index)]
            if let value { arguments.append(value) }
            let result = try await CommandRunner.run(executablePath, arguments)
            guard result.status == 0 else {
                let detail = result.errorOutput.isEmpty ? result.output : result.errorOutput
                throw AppServiceError.commandFailed(detail)
            }
        }
    }
}
