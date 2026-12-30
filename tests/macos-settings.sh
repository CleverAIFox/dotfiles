#!/bin/bash
# macos/macos-settings.sh 시험: A2 OrbStack 로그인할 때 켜기의 적용과 확인. 명령은 모두 흉내다.
set -uo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/macos/macos-settings.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail=0
ok()  { echo "OK   $1"; }
bad() { echo "틀림 $1"; fail=1; sed 's/^/     /' "$work/out"; }

mkdir -p "$work/bin" "$work/home" "$work/pam"
printf '#auth       sufficient     pam_tid.so\n' > "$work/pam/sudo_local.template"
fake() { printf '#!/bin/bash\necho "%s $*" >> "$LOG"\n%s\n' "$1" "$2" > "$work/bin/$1"; chmod +x "$work/bin/$1"; }
for c in defaults pmset osascript killall socketfilterfw; do fake "$c" 'true'; done
fake sudo '[ "$1" = tee ] && cat > /dev/null; true'
fake orbctl '[ "$1 $2" = "config show" ] && printf "app.start_at_login: %s\napp.wait_for_container_stop: false\n" "$ORB"; true'
run() {
    : > "$work/log"
    env -i HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" LOG="$work/log" \
        FW_BIN="$work/bin/socketfilterfw" PAM_DIR="$work/pam" "$@" /bin/bash "$script" "${MODE:-}" > "$work/out" 2>&1
}

if run && grep -qxF "orbctl config set app.start_at_login true" "$work/log"; then ok "적용은 OrbStack을 로그인할 때 켠다"; else bad "적용"; fi
MODE=check run ORB=true
if grep -qxF "OK   OrbStack 로그인할 때 켜짐" "$work/out"; then ok "켜져 있으면 확인이 OK"; else bad "확인 OK"; fi
MODE=check run ORB=false
if grep -qF "틀림 OrbStack 로그인할 때 안 켜짐 (false)" "$work/out"; then ok "꺼져 있으면 확인이 틀림"; else bad "확인 틀림"; fi
if ! grep -q "orbctl config set" "$work/log"; then ok "확인은 아무것도 바꾸지 않는다"; else bad "확인이 바꿨다"; fi

exit "$fail"
