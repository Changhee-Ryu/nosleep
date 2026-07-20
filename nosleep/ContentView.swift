import SwiftUI

struct ContentView: View {
    @StateObject private var model = AppModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                powerCard
                screenLockCard
                fanCard
                safetyNotice
            }
            .padding(28)
            .frame(maxWidth: 780)
        }
        .frame(minWidth: 700, minHeight: 720)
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
        .confirmationDialog(
            "수동 팬 제어를 적용할까요?",
            isPresented: $model.showsFanRiskConfirmation,
            titleVisibility: .visible
        ) {
            Button("수동 팬 제어 적용", role: .destructive) {
                Task { await model.applyFanMinimum() }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("Apple Silicon의 시스템 열 관리에 간섭할 수 있습니다. 작업을 마치면 반드시 자동 모드로 복원하세요.")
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
                Text("잠자기, 화면 잠금, 냉각을 한곳에서 관리합니다")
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
            VStack(spacing: 16) {
                Toggle(isOn: Binding(
                    get: { model.preventsIdleSleep },
                    set: { model.setIdleSleepPrevention($0) }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("앱 실행 중 유휴 잠자기 방지")
                            .fontWeight(.medium)
                        Text("caffeinate를 사용하며 앱을 종료하면 자동 해제됩니다.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Divider()
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("배터리 사용 중 시스템 잠자기")
                            .fontWeight(.medium)
                        Text("pmset -b disablesleep · 관리자 승인 필요")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadge(
                        text: model.batterySleepState.title,
                        color: model.batterySleepState == .disabled ? .orange : .green
                    )
                    Button("허용") { Task { await model.setBatterySleepDisabled(false) } }
                        .disabled(model.isChangingPowerSetting)
                    Button("차단") { Task { await model.setBatterySleepDisabled(true) } }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.isChangingPowerSetting)
                }
                Text("덮개를 닫은 상태의 동작은 Mac 모델과 macOS 정책에 따라 강제로 중단될 수 있습니다.")
                    .font(.caption)
                    .foregroundStyle(.orange)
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
                    Text("화면만 잠그고, 활성화한 유휴 잠자기 방지는 유지됩니다.")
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

    private var fanCard: some View {
        SettingsCard(icon: "fan.fill", title: "팬 속도 제어", tint: .cyan) {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.fanStatus)
                            .fontWeight(.medium)
                            .lineLimit(2)
                        Text(model.hasFanTool ? model.fanToolPath : "smc 도구는 앱에 포함되어 있지 않습니다.")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("도구 선택…") { model.chooseFanTool() }
                    Button {
                        Task { await model.refreshFanStatus() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .help("팬 상태 새로고침")
                }

                if model.isAppleSilicon {
                    Label("Apple Silicon의 팬 제어는 공개 API가 아니며 SMC 도구 호환성이 모델마다 다릅니다.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                HStack(spacing: 14) {
                    Text("1,200")
                        .font(.caption.monospacedDigit())
                    Slider(value: $model.targetFanRPM, in: 1_200...5_500, step: 100)
                        .disabled(!model.hasFanTool)
                    Text("\(Int(model.targetFanRPM)) RPM")
                        .font(.body.monospacedDigit().weight(.semibold))
                        .frame(width: 95, alignment: .trailing)
                }
                HStack {
                    Text(model.usesFixedFanMode
                         ? "smcfan 모드는 수동 목표 속도를 사용합니다. 작업이 끝나면 반드시 자동 모드로 복원하세요."
                         : "classic smc 모드는 최소 속도만 올립니다. macOS는 온도에 따라 더 빠르게 회전시킬 수 있습니다.")
                        .font(.caption)
                        .foregroundStyle(model.usesFixedFanMode ? .orange : .secondary)
                    Spacer()
                    Button(model.usesFixedFanMode ? "자동 모드 복원" : "원래 값 복원") {
                        Task { await model.restoreFanBaselines() }
                    }
                        .disabled(!model.hasFanTool || model.isChangingFan)
                    Button(model.usesFixedFanMode ? "목표 속도 적용" : "최소 속도 적용") {
                        if model.usesFixedFanMode {
                            model.showsFanRiskConfirmation = true
                        } else {
                            Task { await model.applyFanMinimum() }
                        }
                    }
                        .buttonStyle(.borderedProminent)
                        .disabled(!model.hasFanTool || model.isChangingFan)
                }
            }
        }
    }

    private var safetyNotice: some View {
        Label {
            Text("덮개를 닫은 채 가방에 넣지 마세요. 배터리 소모와 발열이 커질 수 있으므로 통풍되는 책상 위에서만 사용하세요.")
        } icon: {
            Image(systemName: "exclamationmark.shield.fill")
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(.orange)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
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

private struct StatusBadge: View {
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
