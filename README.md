# NoSleep

배터리 사용 중 잠자기 설정, 앱 실행 중 유휴 잠자기 방지, 화면 잠금, 팬 제어를 한 화면에서 관리하는 SwiftUI macOS 앱입니다.

## 기능

- 앱 실행 중 `/usr/bin/caffeinate -i`로 유휴 시스템 잠자기 방지
- 관리자 승인 후 `pmset -b disablesleep 1` 적용 및 `0` 복구
- macOS 손쉬운 사용 권한을 이용한 Control-Command-Q 화면 잠금
- 외부 팬 도구 연동
  - classic `smc`: `F0Mn`~`F3Mn` 최소 RPM 설정, 최초 키 값 복원
  - Apple Silicon `smcfan`: 목표 RPM 설정, 시스템 자동 모드 복원

## 실행

1. `nosleep.xcodeproj`를 Xcode에서 엽니다.
2. `nosleep` 스킴을 My Mac에서 실행합니다.
3. 화면 잠금은 처음 한 번 **시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용**에서 NoSleep을 허용합니다.
4. `pmset` 변경과 classic SMC 쓰기는 macOS 관리자 승인 창이 표시됩니다.

앱 샌드박스는 시스템 명령 실행을 위해 꺼져 있습니다. 따라서 현재 구성은 Mac App Store 배포용이 아니라 직접 서명·배포하는 앱을 대상으로 합니다.

## 팬 제어 주의사항

Apple은 macOS용 공개 팬 제어 API를 제공하지 않습니다. 팬 실행 파일은 이 저장소에 포함하지 않으며, 사용 중인 Mac과 호환되고 신뢰할 수 있는 도구를 사용자가 별도로 준비해야 합니다.

- `smc` 파일명 도구는 Intel 계열의 classic SMC 명령 형식을 기대합니다.
- `smcfan` 파일명 도구는 Apple Silicon용 별도 privileged helper가 이미 설치되어 있어야 합니다.
- Apple Silicon 수동 모드는 macOS 열 관리에 간섭할 수 있습니다. 사용 후 앱의 **자동 모드 복원**을 누르세요.
- 어떤 모드에서도 덮개를 닫은 Mac을 가방에 넣지 마세요.

NoSleep은 덮개를 닫은 상태의 계속 실행을 보장하지 않습니다. 해당 동작은 모델과 macOS 정책에 따라 차단될 수 있습니다.
