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

### 맥(포맷 직후)

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install gh chezmoi
gh auth login
chezmoi init --source ~/dev/dotfiles --apply CleverAIFox
cd ~/dev/dotfiles
brew bundle --file macos/Brewfile
bash macos/macos-settings.sh
just setup
```

`chezmoi init`은 이 저장소를 `~/dev/dotfiles`에 받고 `home/`의 파일을 집 폴더에 놓는다. 이후 chezmoi는 이 폴더를 원본으로 쓴다.

### 윈도우 보조기

관리자 PowerShell에서:

```powershell
winget install GitHub.cli Git.Git
gh auth login
gh repo clone CleverAIFox/dotfiles
cd dotfiles\windows
Install-Module Microsoft.WinGet.DSC -Force
winget configure -f windows.winget
powershell -ExecutionPolicy Bypass -File .\remove-apps.ps1
```

`remove-apps.ps1`은 기본이 미리 보기다. 실제로 지우려면 `-Apply`를 붙인다.

## 사용법

| 명령 | 하는 일 |
| --- | --- |
| `bash macos/macos-settings.sh check` | 맥 설정이 파일과 맞는지 확인(아무것도 바꾸지 않음) |
| `brew bundle check --file macos/Brewfile` | 설치 목록과 실제 설치가 맞는지 확인 |
| `chezmoi diff` | 집 폴더 파일과 `home/`의 차이 |
| `winget configure test -f windows\windows.winget` | 윈도우 설정이 파일과 맞는지 확인 |
| `just check` | 커밋 전 검사 전체 실행 |
| `just ship "docs: 무엇을 했나"` | 브랜치 생성 → 커밋 → PR → CI 통과 시 자동 병합 |
| `just sync` | 병합 뒤 main 최신화, 지워진 브랜치 정리 |

main에는 직접 푸시할 수 없다. 모든 변경은 PR과 CI를 거친다.

## 기여

규칙은 [AGENTS.md](AGENTS.md)와 [docs/guides](docs/guides)에 있다.

## 라이선스

[MIT](LICENSE)
