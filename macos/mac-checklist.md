# 맥 복구 체크리스트

- **기기:** MacBook Air M5
- **검증한 판:** macOS 27.3 Golden Gate (2026-12-22 확인)

포맷 뒤 이 문서 하나만 보고 위에서부터 따라간다. 명령으로 되는 설정은 스크립트에 있고, 여기에는 순서와 손으로 할 일만 적는다. 값은 한 곳에만 둔다.

## 0. 판이 바뀌었을 때 (매번 먼저)

1. `sw_vers -productVersion` 결과를 위의 **검증한 판**과 비교한다.
2. 주 번호(27)가 같으면 1절로 간다.
3. 주 번호가 다르면 아래를 순서대로 한다.
   1. 1~3절을 평소처럼 하고 4절의 확인을 모두 돌린다. 판이 바뀌어도 대부분은 그대로 통한다.
   2. **틀림**이 나온 줄만 고친다.
      - 화면 이름이 바뀌었으면 시스템 설정 검색창에 표의 **검색어(한)** 를 넣는다.
      - 그래도 없으면 support.apple.com에서 **검색어(영)** 로 찾는다.
      - 키나 명령이 바뀌었으면 스크립트의 그 줄을 고친다.
   3. 모두 OK가 되면 이 문서의 **검증한 판**과 `check-manual.sh`의 `VERIFIED_MAJOR`를 새 판으로 바꿔 PR로 올린다.

메뉴 경로는 적지 않는다. 판마다 바뀌기 때문이다. 대신 검색어를 적는다.

## 1. 설치 (자동)

README의 한 줄(`macos/restore.sh`)을 붙여 넣는다. 아래를 차례로 하고, 이미 된 단계는 지나간다. 멈추면 고친 뒤 같은 줄을 다시 붙여 넣는다.

1. Homebrew, GitHub 로그인, chezmoi로 이 저장소 받기
2. `brew bundle --file macos/Brewfile`, `mise install`
3. aind `repos.txt`의 저장소 받기, 저장소마다 `just setup`
4. `just hermes`, `just law-mcp`
5. `just models`(`macos/models.txt`의 로컬 모델)
6. `bash macos/macos-settings.sh`
7. `just up`이 있는 저장소마다 `just up`. 실패한 저장소는 끝에 모아 알린다(Ptah는 SSD를 꽂고 다시)

| ID | 파일 | 내용 |
| --- | --- | --- |
| B1–B12 | `macos/Brewfile` | 명령줄 도구 |
| A1–A8 | `macos/Brewfile` | 앱 |
| R1–R6 | `home/dot_config/mise/config.toml` | 언어·도구 판 |
| Z1 | `home/dot_zshrc`, `home/dot_zprofile` | zsh 설정. `~/.local/bin` PATH 줄이 있어 Hermes 설치 스크립트가 rc를 고치지 않는다 |
| Z2 | `home/dot_claude/modify_settings.json.tmpl` | `~/.claude/settings.json`에서 `instructionFiles`(`claude-md-or-agents-md`) 키 하나만 고정. 나머지 키는 그대로 둔다 |
| E1 | `project.just`의 `hermes` | Hermes Agent CLI를 고정한 판으로 설치(브라우저·컴퓨터 사용 드라이버 제외), 함께 깔린 기본 플러그인 google·hermes-mobile-app-connector·qqbot·weixin 제거, 플러그인 자동 업데이트 끄기, `hermes curator pause`로 Skill 자동 정리 멈춤, `~/dev`의 aind·dotfiles·maat·ptah·vault를 `hermes skills trust`로 신뢰 등록. `just hermes`는 `chezmoi apply` 뒤에 한다 |
| E2 | `project.just`의 `law-mcp` | Claude Code에 법제처 law-mcp를 사용자 범위로 연결한다. 이미 연결돼 있으면 건너뛴다 |
| E3 | `macos/models.txt`, `project.just`의 `models` | 둘 이상의 프로젝트가 쓰는 로컬 모델을 받는다. 이미 있으면 건너뛰고, ollama 서버가 꺼져 있으면 받는 동안만 켠다 |

## 2. 손 설정 (스크립트 전)

| ID | 할 일 | 검색어(한) | 검색어(영) | 왜 손으로 |
| --- | --- | --- | --- | --- |
| H1 | Apple 계정 로그인 | Apple 계정 | Apple Account | 로그인은 사람이 한다. 확인도 화면에서 한다: macOS 27에서 MobileMeAccounts가 없어졌고, 남은 단서(`com.apple.cloud.quota`의 altDSID)는 공식 문서에 없다 |
| H2 | FileVault 켜기. 복구 키는 Apple 계정에 맡기지 말고 비밀번호 관리자에 둔다. 저장소·볼트에는 절대 넣지 않는다 | FileVault | FileVault | 켜는 순간 복구 키가 나온다 |
| H3 | Touch ID 지문 등록. 잠금 해제와 암호 자동 입력에 쓴다 | Touch ID | Touch ID | 지문은 사람이 댄다 |
| H4 | 화면 보호기가 시작되거나 화면이 꺼지면 **즉시** 암호를 요구하게 한다 | 잠금 화면 | Lock Screen | 명령은 관리자 암호를 명령줄에 평문으로 넣어야 한다(`sysadminctl -screenLock … -password`) |
| H5 | 나의 Mac 찾기를 꺼 둔다(사용자 결정: 집에서만 사용) | 나의 Mac 찾기 | Find My Mac | 끄면 활성화 잠금도 꺼져 도난 시 초기화를 막지 못함. 확인은 nvram 토큰(공식 문서에 없음)이라 틀려도 경고만 낸다 |
| H7 | 자동 업데이트에서 "보안 응답 및 시스템 파일 설치"를 포함해 모두 켠다 | 자동 업데이트 | Automatic Updates | 판마다 키 반영이 달라 화면에서 켠다. 확인은 명령으로 한다(`com.apple.SoftwareUpdate`의 네 키) |
| H8 | 입력 소스에 한국어 2벌식을 추가하고 Caps Lock으로 한/영 전환 | 입력 소스 | Input Sources | 입력 소스 목록은 defaults로 쓰면 꼬인다 |

## 3. 스크립트 (자동)

```bash
bash macos/macos-settings.sh
```

처음 실행하면 "터미널이 System Events를 제어하려고 합니다" 창이 뜬다(F1 다크 모드). 이 창만 허용한다.

| ID | 내용 |
| --- | --- |
| S3 | 방화벽 |
| S5 | sudo에 Touch ID 사용 (H3 다음) |
| F1–F5, F7, F8, F10 | 화면, Finder, Dock, 자동 수정, 키 반복, 백틱, 스크린샷, 트랙패드 |
| M1, M2, M5, M7 | 저전력, 디스플레이 끄기, 네트워크 깨우기, 화면 보호기 |
| A2 | OrbStack을 로그인할 때 켠다(`orbctl config set app.start_at_login true`). 재부팅 뒤 DB 컨테이너가 뜨게 한다 |

키 반복과 백틱은 로그아웃 후 다시 로그인해야 적용된다.

## 4. 손 설정 (스크립트 후)

| ID | 할 일 | 검색어(한) | 검색어(영) | 판 조건·주의 |
| --- | --- | --- | --- | --- |
| H6 | 충전 한도 80% (배터리 > 충전 옆 ⓘ) | 배터리 | Charge Limit | macOS 26.4 이상, Apple 실리콘. 정확도 보정을 위해 가끔 100%까지 충전하는 건 정상이다. 확인은 powerd 충전 정책(공식 문서에 없음)이라 틀려도 경고만 낸다 |
| H9 | 앱이 권한을 물으면 그때 필요한 것만 허용한다. 전체 디스크 접근은 아무 앱에도 주지 않는다 | 개인정보 보호 | Privacy & Security | 처음 실행할 때 묻는다. 확인은 화면에서 한다: 목록(TCC.db)을 명령으로 읽으려면 터미널에 전체 디스크 접근을 줘야 한다 |
| H10 | Microsoft Office를 SSD의 맥용 설치 파일로 설치하고 인증한다. 키는 문서에 적지 않는다 | — | — | 볼륨 라이선스라 brew로 설치하지 않는다 |
| H12 | `claude`를 실행해 로그인한다 | — | — | 계정 로그인 |
| H17 | `hermes setup`으로 모델과 키를 설정한다(E1 다음). 모델 제공자를 직접 지정한다(중국 모델 제외). API 키는 키체인에만 둔다 | — | — | 계정·키 입력 |
| H13 | `aws login`으로 로그인한다. AWS CLI 2.32 이상이어야 한다 | — | — | 계정 번호는 어디에도 붙여 넣지 않는다 |
| H16 | 로그인 항목에서 쓰지 않는 앱을 끈다. 켜 둘 것은 `macos/login-items.txt`에 적는다 | 로그인 항목 | Login Items | 앱을 깔 때마다 늘어난다. 목록 밖 항목이 켜져 있으면 틀림 |
| H18 | 비밀값은 그 값을 쓰는 저장소의 `secrets.txt`에 있다. 각 저장소에서 `just setup`이 끝에 보여 주는 목록에서 키체인에 없는 항목을 그 저장소에서 `just secret set <이름>`으로 넣는다. 지금은 vault의 온용어 API 키 하나다: `cd ~/dev/vault && just secret set kterm-api`. 값은 `security`가 묻는 창에 입력해 명령 기록에 남기지 않는다 | — | — | 키 입력. 아래 키 목록 참고 |
| H19 | Obsidian(A6)은 vault 저장소를 보는 데만 쓴다(사용자 결정). Vault Readonly Sync로 받은 읽기용 보관함만 연다. 다른 저장소와 작업 폴더 `~/dev/vault`는 보관함으로 열지 않는다. 설치 절차와 토큰 만드는 법은 [vault `tools/readonly-sync/README.md`](https://github.com/CleverAIFox/vault/blob/main/tools/readonly-sync/README.md). iPhone도 같은 절차로 한다 | — | — | 앱 안 설정과 토큰 입력 |

### 키 목록

키 값은 어디에도 적지 않는다. 키체인에 `just secret`으로 넣는 비밀값의 이름, 용도, 재발급 방법은 그 값을 쓰는 저장소의 `secrets.txt`에 있고(`kterm-api`는 [vault `secrets.txt`](https://github.com/CleverAIFox/vault/blob/main/secrets.txt)), 이 표에는 만료와 갱신일만 적는다. gh 토큰처럼 도구가 스스로 관리하는 키와 키체인 밖에 두는 키는 이 표에만 적는다. 갱신일이 오면 새 키를 받아 같은 이름으로 바꿔 넣고 이 표의 만료를 고친다.

| 항목 | 키 | 둔 곳·이름 | 만료 | 갱신 |
| --- | --- | --- | --- | --- |
| H18 | 온용어 API 키 | 키체인 `kterm-api` | 2028-12-25 | 한 달 전(2028-11-25). 재발급은 vault `secrets.txt` |
| H11 | gh 토큰 | 키체인 `gh:_refreshable:github.com`. gh가 만들고 고친다 | 접근 토큰은 gh가 스스로 갱신. 갱신 토큰 만료는 갱신 때마다 뒤로 밀린다(2026-12-26 `gh auth status`: 2027-06-26) | 갱신 토큰 만료 전에 `gh auth login` |
| H19 | GitHub 토큰 `vault-readonly-sync`(선택, 공개 저장소 읽기 전용) | 기기마다 Obsidian 비밀 저장소 | 만들 때 1년 | 만료 전에 새로 만들어 바꿔 넣는다(vault README) |
| H17 | Hermes 모델 제공자 API 키 | 아직 없다(H17 전. 2026-12-26 키체인과 `~/.hermes/.env`에 없음) | 「확인 필요」 | 「확인 필요」 |

## 5. 확인 (끝 판정)

```bash
bash macos/macos-settings.sh check
just check-mac
brew bundle check --file macos/Brewfile
mise ls
chezmoi diff
```

- 앞의 넷은 **틀림 0개** 또는 정상 종료여야 한다. `chezmoi diff`는 출력이 비어 있어야 한다.
- `just check-mac`은 `check-manual.sh`를 돌린다. **눈** 줄(H1, H9)은 화면에서 보고 물으면 y로 답한다. 틀림 0개이고 y면 #4의 맥 체크박스를 체크한다.
- **경고** 줄(H5, H6)은 공식 문서에 없는 방법이라 실패로 세지 않는다. 경고가 나오면 화면에서 확인한다.
- H18(키체인의 `kterm-api`)은 있는지만 보고 값은 읽지 않는다. 없으면 경고와 함께 넣는 명령을 보여 준다.
- H11(gh 로그인)은 README 단계에서 이미 했다. 만료되는 토큰을 쓰고, git 자격 증명 도우미로 gh를 쓰겠냐고 물으면 Yes였는지 여기서 확인된다.
- `check-manual.sh`는 H14(SIP)와 H15(Gatekeeper)도 확인한다. 둘 다 기본으로 켜져 있으니 할 일은 없고, 꺼져 있으면 무언가 잘못된 것이다.

모두 맞으면 복구가 끝난 것이다.

## 이 문서의 규칙

- **ID 체계:** 스크립트와 Brewfile에 있는 ID(S, F, M, B, A, R)는 그대로 쓴다. 손 항목은 H로 쓴다.
- **빈 번호:** 예전 체크리스트의 빈 번호(S1, S2, S4, F6, F9, M3, M4, M6)는 원본이 없어 다시 쓰지 않는다.
- **새 손 항목:** 확인 명령을 `check-manual.sh`에 먼저 넣고 이 표에 한 줄을 더한다. 명령으로 볼 수 없으면 "눈" 줄로 넣는다.
- **자동화된 항목:** 명령으로 바꿀 수 있게 되면 `macos-settings.sh`로 옮기고 이 표에서 지운다.
