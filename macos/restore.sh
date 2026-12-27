#!/bin/bash
# 포맷한 맥을 한 줄로 되살린다. 여러 번 돌려도 된다. 끝난 단계는 건너뛰거나 그대로 지나간다.
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/CleverAIFox/dotfiles/main/macos/restore.sh)"
# 멈추면 고치고 같은 줄을 다시 붙여 넣는다. 처음부터가 아니라 남은 것부터 한다.
# macOS 기본 bash 3.2로 돈다. 결정: docs/adr/0005-한-줄-복구.md
set -euo pipefail

DEV="$HOME/dev"
OWNER=CleverAIFox
BREW="${BREW_BIN:-/opt/homebrew/bin/brew}"

now=""
step() { now="$*"; printf '\n== %s\n' "$now"; }
trap '[ "$?" -eq 0 ] || printf "\n✕ 멈춘 곳: %s\n고친 뒤 같은 줄을 다시 붙여 넣으면 이어서 합니다.\n" "$now"' EXIT

step "Homebrew"
if [ ! -x "$BREW" ]; then
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$("$BREW" shellenv)"

step "GitHub 로그인"
command -v gh >/dev/null || brew install gh
command -v chezmoi >/dev/null || brew install chezmoi
gh auth status >/dev/null 2>&1 || gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git

step "dotfiles 받기와 집 폴더 설정"
if [ -d "$DEV/dotfiles/.git" ]; then
    chezmoi apply
else
    chezmoi init --source "$DEV/dotfiles" --apply "$OWNER"
fi
cd "$DEV/dotfiles"

step "앱과 도구 설치"
brew bundle --file macos/Brewfile
mise install
eval "$(mise activate bash --shims)"
export PATH="$HOME/.local/bin:$PATH"

step "저장소 받기"
# 목록의 원본은 aind의 repos.txt다. 새 프로젝트를 just new로 만들면 여기도 저절로 따라온다.
[ -d "$DEV/aind/.git" ] || gh repo clone "$OWNER/aind" "$DEV/aind"
repos=()
while read -r name path _ <&3; do
    case "$name" in ''|'#'*) continue ;; esac
    path="${path/#\~/$HOME}"
    [ -n "$path" ] || path="$DEV/${name##*/}"
    [ -d "$path/.git" ] || gh repo clone "$name" "$path"
    repos+=("$path")
done 3< "$DEV/aind/repos.txt"

step "저장소마다 준비(just setup)"
for path in "$DEV/aind" "${repos[@]}"; do
    (cd "$path" && just setup)
done

step "Hermes와 law-mcp"
just hermes
just law-mcp

step "로컬 모델"
just models

step "맥 설정"
bash macos/macos-settings.sh

step "프로젝트 켜기(just up)"
# just up이 있는 저장소만. 비밀값이 없으면 여기서 묻고, 데이터 백업이 있으면 되살린다.
later=()
for path in "${repos[@]}"; do
    case " $(cd "$path" && just --summary 2>/dev/null) " in *' up '*) ;; *) continue ;; esac
    (cd "$path" && just up) || later+=("$path")
done

now=""
printf '\n== 끝\n'
if [ "${#later[@]}" -gt 0 ]; then
    printf '✕ 아직 못 켠 것: %s\n   그 폴더에서 just up을 다시 하세요(Ptah는 SSD를 꽂고).\n' "${later[@]}"
fi
printf '손으로 할 것은 macos/mac-checklist.md의 2절과 4절입니다. 다 하면 just check-mac\n'
