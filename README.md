# NoSleep

<p align="center">
  <img src="nosleep/Assets.xcassets/AppIcon.appiconset/AppIcon-256.png" width="128" alt="NoSleep 앱 아이콘">
</p>

NoSleep은 별도의 잠자기 방지 유틸리티를 설치하기 어려운 환경에서 사용할 수 있도록 만든 작은 macOS 메뉴 막대 앱입니다.

macOS에 기본으로 포함된 `caffeinate`와 `pmset` 명령을 간단한 화면으로 제어하고, 실제 적용 상태를 다시 확인합니다. 부가 기능으로 즉시 화면 잠금을 제공합니다.

## 주요 기능

- 앱 실행 중 유휴 잠자기 차단
- 배터리 사용 중 시스템 잠자기 허용/차단
- 명령 실행 후 macOS에서 실제 적용 상태 확인
- 메뉴 막대에서 현재 상태와 기능 제어
- Control–Command–Q 방식의 즉시 화면 잠금
- Apple Silicon 및 Intel Mac 표시

## 다운로드 및 실행

1. [GitHub Releases](https://github.com/Changhee-Ryu/nosleep/releases)에서 최신 `NoSleep-v1.0.0-universal-unsigned.zip`을 받습니다.
2. 압축을 풀고 `NoSleep.app`을 **응용 프로그램** 폴더로 옮깁니다.
3. `NoSleep.app`을 한 번 실행합니다.
4. macOS가 실행을 차단하면 **시스템 설정 > 개인정보 보호 및 보안**을 열고, 보안 항목에서 **확인 없이 열기**를 선택합니다.
5. 확인 창에서 **열기**를 선택합니다. 이후에는 일반적인 방법으로 실행할 수 있습니다.

GitHub Release는 Mac App Store용이 아닌 **무서명 직접 배포본**입니다. Apple의 개발자 서명과 공증을 거치지 않았으므로 최초 실행 시 macOS의 “확인되지 않은 개발자” 안내와 위의 수동 실행 절차가 필요합니다. 출처를 신뢰할 수 있는 경우에만 실행하세요.

배포 ZIP은 Apple Silicon과 Intel Mac을 모두 지원하는 Universal Binary입니다.

## 권한과 관리자 암호

NoSleep은 관리자 암호를 저장하거나 외부로 전송하지 않습니다.

| 기능 | 내부 동작 | 필요한 권한 |
| --- | --- | --- |
| 유휴 잠자기 차단 | `/usr/bin/caffeinate -i` | 없음 |
| 배터리 시스템 잠자기 차단 | `pmset -b disablesleep 1` | 변경할 때 macOS 관리자 승인 |
| 배터리 시스템 잠자기 허용 | `pmset -b disablesleep 0` | 변경할 때 macOS 관리자 승인 |
| 화면 잠금 | Control–Command–Q 키 이벤트 | 최초 1회 손쉬운 사용 권한 |

`pmset`은 시스템 전원 설정을 변경하므로 macOS가 표준 관리자 인증 창을 표시합니다. NoSleep은 `/usr/bin/osascript`를 통해 이 인증 창을 요청할 뿐, 입력한 암호를 직접 읽을 수 없습니다.

화면 잠금은 처음 한 번 **시스템 설정 > 개인정보 보호 및 보안 > 손쉬운 사용**에서 NoSleep을 허용해야 합니다.

## 상태 표시

- **차단 적용됨**: NoSleep이 실행한 `caffeinate` 프로세스의 `PreventUserIdleSystemSleep` assertion을 macOS에서 확인했습니다.
- **잠자기 차단 적용됨**: 배터리 전원에 `disablesleep 1`이 적용돼 시스템 잠자기를 하지 않도록 설정된 상태입니다.
- **잠자기 허용 중**: 해당 차단 설정이 꺼져 있어 macOS가 필요할 때 잠자기에 들어갈 수 있습니다.

## 주의사항

- 덮개를 닫은 상태의 계속 실행은 Mac 모델과 macOS 정책에 따라 차단될 수 있습니다.
- 잠자기 차단 중에는 배터리가 빠르게 소모되고 발열할 수 있습니다.
- Mac을 가방에 넣은 상태로 사용하지 말고 통풍되는 책상 위에서 사용하세요.
- `pmset` 설정은 앱을 종료해도 유지될 수 있으므로, 필요가 끝나면 앱에서 **잠자기 허용**으로 복구하세요.

## 소스에서 빌드

요구사항:

- macOS 13 Ventura 이상
- Xcode

```bash
git clone git@github.com:Changhee-Ryu/nosleep.git
cd nosleep
xcodebuild \
  -project nosleep.xcodeproj \
  -scheme nosleep \
  -configuration Debug \
  -derivedDataPath .build \
  CODE_SIGNING_ALLOWED=NO \
  build
```

앱 샌드박스는 시스템 명령 실행을 위해 꺼져 있습니다. 현재 구성은 Mac App Store가 아닌 직접 배포를 대상으로 합니다.

## 무서명 Release 빌드

Release 버전은 Xcode 프로젝트의 `MARKETING_VERSION`, ZIP 파일명, Git 태그를 함께 맞춥니다. 현재 GitHub Release에는 코드 서명을 적용하지 않습니다.

```bash
xcodebuild \
  -project nosleep.xcodeproj \
  -scheme nosleep \
  -configuration Release \
  -derivedDataPath .build/release \
  CODE_SIGNING_ALLOWED=NO \
  build
```

첫 공개 버전은 `1.0.0`, Git 태그는 `v1.0.0`입니다.

생성된 `NoSleep.app`이 Apple Silicon과 Intel Mac을 모두 지원하는지 게시 전에 확인합니다.

```bash
lipo -archs .build/release/Build/Products/Release/nosleep.app/Contents/MacOS/nosleep
```

출력에 `arm64 x86_64`가 모두 포함되어 있어야 합니다. 배포 ZIP 파일명은 `NoSleep-v1.0.0-universal-unsigned.zip`을 사용합니다.

## 라이선스

이 프로젝트의 소스 코드는 [MIT License](LICENSE)로 배포됩니다.
