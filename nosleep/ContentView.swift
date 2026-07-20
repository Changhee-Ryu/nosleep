import SwiftUI

struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                powerCard
                screenLockCard
                safetyNotice
            }
            .padding(28)
            .frame(maxWidth: 780)
        }
        .frame(minWidth: 700, minHeight: 570)
        .background(Color(nsColor: .windowBackgroundColor))
        .task { await model.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshAccessibilityStatus()
        }
        .alert("NoSleep", isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("확인", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 31, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(.indigo.gradient, in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text("NoSleep")
                    .font(.largeTitle.bold())
                Text("잠자기 상태를 명확하게 확인하고 제어합니다")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(model.architecture == "arm64" ? "Apple Silicon" : "Intel")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.quaternary, in: Capsule())
        }
    }

    private var powerCard: some View {
        SettingsCard(icon: "bolt.fill", title: "잠자기 제어", tint: .indigo) {
            VStack(spacing: 18) {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("앱 실행 중 유휴 잠자기 차단")
                            .fontWeight(.medium)
                        Text(idleSleepDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadge(
                        text: model.idleSleepState.title,
                        color: idleSleepStatusColor
                    )
                    Toggle("", isOn: Binding(
                        get: { model.preventsIdleSleep },
                        set: { model.setIdleSleepPrevention($0) }
                    ))
                    .labelsHidden()
                }

                Divider()

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("배터리 사용 중 시스템 잠자기")
                            .fontWeight(.medium)
                        Text(systemSleepDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadge(
                        text: model.batterySleepState.title,
                        color: batterySleepStatusColor
                    )
                    Button("잠자기 허용") {
                        Task { await model.setBatterySleepDisabled(false) }
                    }
                    .disabled(model.isChangingPowerSetting)
                    Button("잠자기 차단") {
                        Task { await model.setBatterySleepDisabled(true) }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.isChangingPowerSetting)
                }

                Text("‘차단 적용됨’은 Mac이 자동으로 시스템 잠자기에 들어가지 않도록 설정됐다는 뜻입니다.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.indigo)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var screenLockCard: some View {
        SettingsCard(icon: "lock.fill", title: "화면 잠금", tint: .blue) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Control–Command–Q 방식으로 즉시 잠금")
                        .fontWeight(.medium)
                    Text("화면만 잠그며, 적용된 잠자기 차단 상태는 유지됩니다.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !model.accessibilityGranted {
                    Button("권한 허용") { model.requestAccessibility() }
                }
                Button("지금 잠그기") { model.lockScreen() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var safetyNotice: some View {
        Label {
            Text("덮개를 닫은 상태의 계속 실행은 Mac 모델과 macOS 정책에 따라 차단될 수 있습니다. 가방에 넣지 말고 통풍되는 책상 위에서만 사용하세요.")
        } icon: {
            Image(systemName: "exclamationmark.shield.fill")
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(.orange)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }

    private var idleSleepDescription: String {
        switch model.idleSleepState {
        case .inactive: "현재 유휴 잠자기가 허용됩니다. 켜면 macOS assertion을 확인합니다."
        case .checking: "caffeinate 실행 후 macOS assertion을 확인하고 있습니다."
        case .active: "macOS에서 유휴 시스템 잠자기 차단 assertion을 확인했습니다."
        case .failed: "assertion을 확인하지 못해 차단 기능을 해제했습니다."
        }
    }

    private var systemSleepDescription: String {
        switch model.batterySleepState {
        case .enabled: "배터리 전원에서 시스템 잠자기가 허용된 상태입니다."
        case .disabled: "배터리 전원에서 시스템 잠자기 차단이 적용된 상태입니다."
        case .unknown: "macOS에서 현재 설정값을 읽지 못했습니다."
        }
    }

    private var idleSleepStatusColor: Color {
        switch model.idleSleepState {
        case .active: .green
        case .checking: .blue
        case .failed: .red
        case .inactive: .secondary
        }
    }

    private var batterySleepStatusColor: Color {
        switch model.batterySleepState {
        case .disabled: .green
        case .enabled: .secondary
        case .unknown: .red
        }
    }
}

struct StatusBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color.opacity(0.12), in: Capsule())
    }
}

private struct SettingsCard<Content: View>: View {
    let icon: String
    let title: String
    let tint: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: icon)
                .font(.title3.bold())
                .foregroundStyle(tint)
            content
        }
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(.quaternary, lineWidth: 1)
        }
    }
}
