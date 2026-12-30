# dotfiles

맥·윈도우 설정을 코드로 관리하는 저장소. 포맷 뒤 한 번에 복구한다

## 구조

| 폴더 | 내용 | 적용 도구 |
| --- | --- | --- |
| `home/` | 집 폴더에 놓이는 파일(mise 전역 설정 등). `.chezmoiroot`가 이 폴더를 가리킨다 | chezmoi |
| `macos/` | Brewfile, 시스템 설정 스크립트(적용·확인 겸용) | brew bundle, bash |
| `windows/` | winget 구성 파일, 기본 앱 제거 스크립트 | winget configure, PowerShell |

설정 하나는 한 파일에만 적는다. 같은 값을 chezmoi와 스크립트에 동시에 두지 않는다. 결정 이유는 [docs/adr/0001](docs/adr/0001-저장소-구조.md).

## 설치

포맷 직후 저장소를 받는 데까지만 여기 적는다. 그다음 순서, 손으로 할 설정, 끝 판정은 체크리스트 하나에 있다.

### 맥

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/CleverAIFox/dotfiles/main/macos/restore.sh)"
```

[macos/restore.sh](macos/restore.sh)가 Homebrew, GitHub 로그인, chezmoi로 이 저장소 받기, 앱과 도구 설치, aind `repos.txt`의 저장소 받기와 `just setup`, Hermes와 law-mcp, 로컬 모델, 맥 설정, 저장소마다 `just up`(있는 저장소만)을 차례로 한다. 멈추면 고친 뒤 같은 줄을 다시 붙여 넣으면 남은 것부터 한다. 결정: [docs/adr/0005-한-줄-복구.md](docs/adr/0005-한-줄-복구.md). 다음은 [macos/mac-checklist.md](macos/mac-checklist.md)의 2절.

확인: 2026-12-30 이 맥에서 두 번 돌렸다. 첫 번째가 brew 패키지 다섯 개(git, mise, chezmoi, awscli, ollama)와 obsidian을 올렸고, 두 번째에서 brew·cask·mise 판, 로컬 모델, chezmoi 차이, 저장소 상태, 맥 설정이 바뀌지 않았다. 빈 맥 시험은 다음 포맷 때 한다(dotfiles#36).

### 윈도우

관리자 PowerShell에서:

```powershell
winget install --id GitHub.cli -e
winget install --id Git.Git -e
```

PowerShell을 새로 연 뒤(경로 반영):

```powershell
gh auth login
New-Item -ItemType Directory -Force "$HOME\dev" | Out-Null
gh repo clone CleverAIFox/dotfiles "$HOME\dev\dotfiles"
```

다음은 [windows/windows-checklist.md](windows/windows-checklist.md).

## 사용법

| 명령 | 하는 일 |
| --- | --- |
| `bash macos/macos-settings.sh check` | 맥 설정이 파일과 맞는지 확인(아무것도 바꾸지 않음) |
| `brew bundle check --file macos/Brewfile` | 설치 목록과 실제 설치가 맞는지 확인 |
| `chezmoi diff` | 집 폴더 파일과 `home/`의 차이 |
| `winget configure test -f windows\windows.winget` | 윈도우 설정이 파일과 맞는지 확인 |
| `bash macos/check-manual.sh` / `windows\check-manual.ps1` | 손 설정 확인 |
| `just check` | 커밋 전 검사 전체 실행 |
| `just ship "docs: 무엇을 했나"` | 브랜치 생성 → 커밋 → PR → CI 통과 시 자동 병합 |
| `just sync` | 병합 뒤 main 최신화, 지워진 브랜치 정리 |

main에는 직접 푸시할 수 없다. 모든 변경은 PR과 CI를 거친다.

## 기여

규칙은 [AGENTS.md](AGENTS.md)와 [docs/guides](docs/guides)에 있다.

## 라이선스

[MIT](LICENSE)
