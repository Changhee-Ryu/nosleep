//
//  nosleepApp.swift
//  nosleep
//
//  Created by 06070 on 7/20/26.
//

import SwiftUI

@main
struct nosleepApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .defaultSize(width: 780, height: 780)

        Settings {
            VStack(alignment: .leading, spacing: 8) {
                Text("NoSleep")
                    .font(.title2.bold())
                Text("시스템 설정은 메인 창에서 관리할 수 있습니다.")
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(width: 380)
        }
    }
}
