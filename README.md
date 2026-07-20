# NoSleep

배터리 사용 중 시스템 잠자기 설정, 앱 실행 중 유휴 잠자기 차단, 화면 잠금을 메인 창과 macOS 메뉴 막대에서 관리하는 SwiftUI 앱입니다.

## 기능

- 앱 실행 중 `/usr/bin/caffeinate -i`로 유휴 시스템 잠자기 차단
- 실행한 `caffeinate` PID가 macOS `PreventUserIdleSystemSleep` assertion을 보유하는지 확인
- 관리자 승인 후 `pmset -b disablesleep 1` 적용 및 `0` 복구
- `pmset -g` 결과로 시스템 잠자기 차단 적용 여부 재확인
- macOS 손쉬운 사용 권한을 이용한 Control-Command-Q 화면 잠금
- 메뉴 막대에서 상태 확인, 잠자기 제어, 화면 잠금, 메인 창 열기

## 상태 의미

- **차단 적용됨**: 앱이 실행한 `caffeinate`의 유휴 시스템 잠자기 차단 assertion을 macOS에서 확인했습니다.
- **잠자기 차단 적용됨**: 배터리 전원에 `pmset -b disablesleep 1`이 적용되어 시스템 잠자기를 하지 않도록 설정된 상태입니다.
- **잠자기 허용 중**: 해당 차단 설정이 꺼져 있어 macOS가 필요할 때 잠자기에 들어갈 수 있습니다.

## 실행

1. `nosleep.xcodeproj`를 Xcode에서 엽니다.
2. `nosleep` 스킴을 My Mac에서 실행합니다.
3. 화면 잠금은 처음 한 번 **시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용**에서 NoSleep을 허용합니다.
4. `pmset` 변경 시 macOS 관리자 승인 창이 표시됩니다.

앱 샌드박스는 시스템 명령 실행을 위해 꺼져 있습니다. 현재 구성은 Mac App Store가 아닌 직접 서명·배포하는 앱을 대상으로 합니다.

NoSleep은 덮개를 닫은 상태의 계속 실행을 보장하지 않습니다. 해당 동작은 Mac 모델과 macOS 정책에 따라 차단될 수 있습니다.
