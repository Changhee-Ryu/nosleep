import AppKit
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("NoSleep", systemImage: model.menuBarIconName)
                    .font(.headline)
                Spacer()
                StatusBadge(text: model.idleSleepState.title, color: idleStatusColor)
            }

            Toggle("앱 실행 중 유휴 잠자기 차단", isOn: Binding(
                get: { model.preventsIdleSleep },
                set: { model.setIdleSleepPrevention($0) }
            ))

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("배터리 시스템 잠자기")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(model.batterySleepState.title)
                    .font(.body.weight(.semibold))
                HStack {
                    Button("잠자기 허용") {
                        Task { await model.setBatterySleepDisabled(false) }
                    }
                    Button("잠자기 차단") {
                        Task { await model.setBatterySleepDisabled(true) }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .disabled(model.isChangingPowerSetting)
            }

            Divider()

            HStack {
                Button("화면 잠금") { model.lockScreen() }
                Spacer()
                Button("메인 창 열기") {
                    openWindow(id: "main")
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
            }

            Button("NoSleep 종료") {
                NSApplication.shared.terminate(nil)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 340)
        .task { await model.refresh() }
    }

    private var idleStatusColor: Color {
        switch model.idleSleepState {
        case .active: .green
        case .checking: .blue
        case .failed: .red
        case .inactive: .secondary
        }
    }
}
