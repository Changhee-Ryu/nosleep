import SwiftUI

@main
struct nosleepApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("NoSleep", id: "main") {
            ContentView(model: model)
        }
        .defaultSize(width: 780, height: 650)

        MenuBarExtra {
            MenuBarView(model: model)
        } label: {
            Label("NoSleep", systemImage: model.menuBarIconName)
        }
        .menuBarExtraStyle(.window)

        Settings {
            VStack(alignment: .leading, spacing: 8) {
                Text("NoSleep")
                    .font(.title2.bold())
                Text("메인 창 또는 메뉴 막대에서 잠자기 상태를 관리할 수 있습니다.")
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(width: 430)
        }
    }
}
