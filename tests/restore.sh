#!/bin/bash
# macos/restore.sh 시험: 빈 맥, 이어서 하기, 두 번째 실행, 못 켠 프로젝트. 명령은 모두 흉내다.
set -uo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/macos/restore.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail=0
ok()  { echo "OK   $1"; }
bad() { echo "틀림 $1"; fail=1; sed 's/^/     /' "$work/out"; }

fresh() { # 빈 맥 하나
    rm -rf "$work/home" "$work/bin" "$work/state" "$work/log"
    mkdir -p "$work/home" "$work/bin" "$work/state"
    : > "$work/log"
    fake curl 'echo "touch \"$S/brew\"; install -m 755 \"$S/../brew.tmpl\" \"$BREW_BIN\""'
    fake gh '
      case "$1 $2" in
        "auth status") [ -e "$S/gh" ] ;;
        "auth login") touch "$S/gh" ;;
        "repo clone") mkdir -p "$4/.git"
          [ "${4##*/}" = aind ] && printf "# 목록\nCleverAIFox/vault ~/dev/vault\nCleverAIFox/ptah ~/dev/ptah\nCleverAIFox/dotfiles ~/dev/dotfiles\n" > "$4/repos.txt"; true ;;
      esac'
    fake chezmoi '[ "$1" = init ] && mkdir -p "$3/.git" "$3/macos" && printf "echo 맥설정 >> \"$LOG\"\n" > "$3/macos/macos-settings.sh"; true'
    fake mise 'true'
    fake just '
      case "$1" in
        --summary) [ "${PWD##*/}" = ptah ] && echo "setup up check" || echo "setup check" ;;
        up) [ -z "${UP_FAILS:-}" ] ;;
        "${JUST_FAILS:-없음}") exit 1 ;;
      esac'
    printf '#!/bin/bash\necho "brew $*" >> "$LOG"\n[ "$1" = shellenv ] && echo ":"\ntrue\n' > "$work/brew.tmpl"
}
fake() { printf '#!/bin/bash\n[ "%s" = curl ] || [ "$1" = --summary ] || echo "%s $* @${PWD##*/}" >> "$LOG"\n%s\n' "$1" "$1" "$2" > "$work/bin/$1"; chmod +x "$work/bin/$1"; }
run() { env -i HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" S="$work/state" LOG="$work/log" BREW_BIN="$work/bin/brew" "$@" /bin/bash "$script" > "$work/out" 2>&1; }
has() { grep -qF -- "$1" "$work/log"; }

fresh
if run && has "gh auth login" && has "chezmoi init --source $work/home/dev/dotfiles --apply CleverAIFox" \
    && has "brew bundle" && has "gh repo clone CleverAIFox/vault" && has "gh repo clone CleverAIFox/ptah" \
    && has "just setup @aind" && has "just setup @ptah" && has "just models" && has "맥설정" \
    && has "just up @ptah" && ! has "just up @vault"; then ok "빈 맥"; else bad "빈 맥"; fi

: > "$work/log"
if run && ! has "auth login" && ! has "repo clone" && ! has "chezmoi init" && has "just up @ptah"; then ok "두 번째는 받은 것을 다시 받지 않는다"; else bad "두 번째"; fi

fresh
if ! run JUST_FAILS=models && grep -q "멈춘 곳: 로컬 모델" "$work/out" && ! has "just up"; then ok "실패하면 멈춘 곳을 알린다"; else bad "실패"; fi
if run && has "just up @ptah"; then ok "이어서 한다"; else bad "이어서"; fi

fresh
if run UP_FAILS=1 && grep -q "아직 못 켠 것: .*/ptah" "$work/out"; then ok "못 켠 프로젝트가 있어도 끝까지 가고 알린다"; else bad "못 켠 프로젝트"; fi

exit "$fail"
