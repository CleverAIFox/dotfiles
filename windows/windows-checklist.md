# 윈도우 복구 체크리스트

- **기기:** Legion Y540 (보조기, 개발하지 않음). 새 윈도우 기기도 같은 절차를 쓴다. Lenovo 전용 항목(Vantage, H6)은 Lenovo 기기에서만 한다
- **검증한 판:** Windows 11 26H2, 빌드 26300 (2026-12-22 확인)

README의 윈도우 절차(gh·git 설치, 로그인, `$HOME\dev\dotfiles`로 받기)를 끝낸 뒤 이 문서만 보고 위에서부터 따라간다. 명령으로 되는 설정은 `windows.winget`과 `remove-apps.ps1`에 있고, 여기에는 순서와 손으로 할 일만 적는다. 값은 한 곳에만 둔다.

## 0. 판이 바뀌었을 때 (매번 먼저)

1. 관리자 PowerShell에서 아래 명령을 돌려 결과를 위의 **검증한 판**과 비교한다.
   ```powershell
   (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion
   ```
2. 같으면 1절로 간다.
3. 다르면 아래를 순서대로 한다.
   1. 1~3절을 평소처럼 하고 4절의 확인을 모두 돌린다.
   2. **틀림**이 나온 줄만 고친다.
      - 화면 이름이 바뀌었으면 설정 앱 검색창에 표의 **검색어(한)** 를 넣는다.
      - 그래도 없으면 support.microsoft.com에서 **검색어(영)** 로 찾는다.
      - 레지스트리 값이나 리소스 이름이 바뀌었으면 `windows.winget`의 그 항목을 고친다.
   3. 모두 OK가 되면 이 문서의 **검증한 판**과 `check-manual.ps1`의 `$VerifiedVersion`을 새 판으로 바꿔 PR로 올린다.

메뉴 경로는 적지 않는다. 판마다 바뀌기 때문이다. 대신 검색어를 적는다.

## 1. 손 설정 (자동화 전)

| ID | 할 일 | 검색어(한) | 검색어(영) | 왜 손으로·주의 |
| --- | --- | --- | --- | --- |
| H1 | 정품 인증을 확인한다. 제품 키는 어떤 문서에도 적지 않는다 | 정품 인증 | Activation | 키 입력은 사람이 한다 |
| H2 | Windows 업데이트를 모두 설치하고 다시 시작한다. "최신 상태"가 나올 때까지 반복한다 | Windows 업데이트 | Windows Update | 재시작이 여러 번 필요하다 |
| H3 | 장치 암호화(Pro는 BitLocker)를 켠다. 복구 키는 비밀번호 관리자에 둔다 | 장치 암호화 | Device encryption | 24H2부터 Modern Standby 요건이 빠져 이 기기도 대상이다. TPM과 보안 부팅이 켜져 있어야 한다. 보안 부팅이 꺼져 있으면 이 순서로 켠다: 복구 키 확인 → BitLocker 보호 일시 중지 → BIOS에서 보안 부팅 켜기 → 보호 다시 켜기 → 관리자 PowerShell에서 `Confirm-SecureBootUEFI`가 `True`인지 확인 |
| H4 | Windows Hello PIN을 설정한다. 지문·얼굴 인식 장치가 있는 기기면 함께 등록한다 | 로그인 옵션 | Sign-in options | Y540에는 지문 센서가 없어 PIN만 쓴다 |

## 2. 자동 설정

관리자 PowerShell에서 `$HOME\dev\dotfiles`로 이동해 아래 명령을 차례로 돌린다.

```powershell
winget configure validate -f windows\windows.winget
winget configure -f windows\windows.winget
powershell -ExecutionPolicy Bypass -File windows\remove-apps.ps1
powershell -ExecutionPolicy Bypass -File windows\remove-apps.ps1 -Apply
```

- `winget configure`가 "사용하도록 설정되지 않음"이라고 하면 `winget configure --enable`을 먼저 돌린다.
- DSC 모듈은 처음 적용할 때 자동으로 받는다.
- `remove-apps.ps1`은 처음에 미리 보기로 돌린다. 목록을 확인한 뒤 `-Apply`를 붙여 실제로 지운다.

| ID | 파일 | 내용 |
| --- | --- | --- |
| D1–D4, A6–A9, B2, B4, B5 | `windows.winget` | 다크 모드, 탐색기, 작업 표시줄, 클립보드, 투명 효과, 게임 모드, 빠른 시작, 광고·추천 끄기 |
| (앱) | `windows.winget` | Vantage, Chrome, VLC, ImageGlass, Obsidian, Git, GitHub CLI |
| X1–X8 등 | `remove-apps.ps1` | 기본 앱 제거 |

레지스트리 항목 일부는 로그아웃 후 다시 로그인해야 보인다.

## 3. 손 설정 (자동화 후)

| ID | 할 일 | 검색어 | 주의 |
| --- | --- | --- | --- |
| H5 | Microsoft Defender 실시간 보호가 켜져 있는지 본다 | 바이러스 및 위협 방지 | 꺼져 있으면 다른 백신이 깔렸는지 본다 |
| H6 | Lenovo Vantage에서 배터리 보호(Conservation) 모드를 켠다. 충전이 60% 안팎에서 멈춘다 | Vantage 앱의 전원 | 충전기를 꽂아 두는 보조기라 배터리 수명을 지킨다. 밖에 들고 나갈 때만 끈다 |
| H7 | Chrome에 로그인하고 동기화를 켠다 | Chrome의 동기화 | — |
| H8 | 볼트를 받는다: `gh repo clone CleverAIFox/vault "$HOME\dev\vault"`. Obsidian에서 그 폴더를 보관함으로 연다 | Obsidian의 보관함 열기 | 보기 전용. 여기서 고치지 않는다(쓰기는 맥의 Claude Code). 최신으로 받을 때는 그 폴더에서 `git pull` |

## 4. 확인 (끝 판정)

관리자 PowerShell에서 돌린다.

```powershell
winget configure test -f windows\windows.winget
powershell -ExecutionPolicy Bypass -File windows\check-manual.ps1
```

- `winget configure test`는 모든 항목이 맞아야 한다.
- `check-manual.ps1`은 틀림이 0개여야 한다. **눈** 줄(H2, H4, H6, H7)은 화면에서 본다.

모두 맞으면 복구가 끝난 것이다.

## 이 문서의 규칙

- **ID 체계:** `windows.winget`과 `remove-apps.ps1`에 있는 ID(D, A, B, X)는 그대로 쓴다. 손 항목은 H로 쓴다.
- **빈 번호:** 예전 체크리스트의 빈 번호(A1–A5, B1, B3)는 원본이 없어 다시 쓰지 않는다.
- **새 손 항목:** 확인 명령을 `check-manual.ps1`에 먼저 넣고 이 표에 한 줄을 더한다.
- **자동화된 항목:** `windows.winget`으로 옮길 수 있게 되면 옮기고 이 표에서 지운다.
