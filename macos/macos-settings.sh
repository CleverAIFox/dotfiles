#!/bin/bash
# 맥 설정 — 2026-12-06 수정본 (-currentHost 위치 오류 수정) (macOS 27 Golden Gate, MacBook Air M5)
#
# 적용: bash macos-settings.sh          (관리자 암호를 한 번 묻는다)
# 확인: bash macos-settings.sh check    (아무것도 바꾸지 않고 기대값과 비교만 한다)
#
# 설정마다 한 줄씩 적고, 같은 줄이 적용과 확인에 함께 쓰인다(값을 두 곳에 적지 않는다).
# 여러 번 실행해도 결과는 같다.
# 명령으로 바꿀 수 없는 설정은 mac-checklist.md에 있다.

set -euo pipefail

MODE="${1:-apply}"
if [ "$MODE" != "apply" ] && [ "$MODE" != "check" ]; then
  echo "사용법: bash macos-settings.sh [check]"; exit 2
fi
fail=0

ok()  { echo "OK   $*"; }
bad() { echo "틀림 $*"; fail=$((fail+1)); }

# defaults 설정 한 줄: dset [-currentHost] <도메인> <키> <-bool|-int|-string> <값>
# -currentHost는 "defaults -currentHost write ..."처럼 write/read 앞에 와야 한다.
dset() {
  local host=""
  if [ "$1" = "-currentHost" ]; then host="-currentHost"; shift; fi
  local domain="$1" key="$2" type="$3" value="$4"
  if [ "$MODE" = check ]; then
    local cur want="$value"
    # shellcheck disable=SC2086
    cur="$(defaults $host read "$domain" "$key" 2>/dev/null || echo '(없음)')"
    if [ "$type" = "-bool" ]; then [ "$value" = true ] && want=1 || want=0; fi
    if [ "$cur" = "$want" ]; then ok "$host $domain $key = $cur"; else bad "$host $domain $key = $cur (기대값 $want)"; fi
  else
    # shellcheck disable=SC2086
    defaults $host write "$domain" "$key" "$type" "$value"
  fi
}

# pmset 설정 한 줄: pset <-b(배터리)|-c(충전 중)> <키> <값>
pset() {
  local side="$1" key="$2" value="$3" sect
  if [ "$MODE" = check ]; then
    [ "$side" = -b ] && sect="Battery Power:" || sect="AC Power:"
    local cur
    cur="$(pmset -g custom | awk -v s="$sect" -v k="$key" '$0==s{f=1;next} /Power:$/{f=0} f && $1==k{print $2}')"
    if [ "$cur" = "$value" ]; then ok "pmset $side $key = $cur"; else bad "pmset $side $key = ${cur:-(없음)} (기대값 $value)"; fi
  else
    sudo pmset "$side" "$key" "$value"
  fi
}

if [ "$MODE" = apply ]; then
  echo "관리자 권한이 필요하다(방화벽, 전원, Touch ID sudo)."
  sudo -v
fi

# ── S3 방화벽 켬 ──
FW="${FW_BIN:-/usr/libexec/ApplicationFirewall/socketfilterfw}"  # FW_BIN·PAM_DIR은 tests/macos-settings.sh가 바꾼다
if [ "$MODE" = check ]; then
  if "$FW" --getglobalstate | grep -qi "enabled"; then ok "방화벽 켜짐"; else bad "방화벽 꺼짐"; fi
else
  sudo "$FW" --setglobalstate on >/dev/null
fi

# ── S5 터미널 sudo를 Touch ID로 ──
# Apple이 제공하는 템플릿(/etc/pam.d/sudo_local.template)의 주석을 푼다. 이 파일은 macOS 업데이트에도 유지된다.
PAM="${PAM_DIR:-/etc/pam.d}"
if [ "$MODE" = check ]; then
  if grep -qE '^auth[[:space:]].*pam_tid' "$PAM/sudo_local" 2>/dev/null; then ok "sudo Touch ID"; else bad "sudo Touch ID 미설정"; fi
else
  if ! grep -qE '^auth[[:space:]].*pam_tid' "$PAM/sudo_local" 2>/dev/null; then
    sed -e 's/^#auth/auth/' "$PAM/sudo_local.template" | sudo tee "$PAM/sudo_local" >/dev/null
  fi
fi

# ── F1 다크 모드 ──
# 처음 실행할 때 "터미널이 System Events를 제어하려고 합니다" 창이 뜨면 허용한다.
if [ "$MODE" = check ]; then
  if [ "$(defaults read -g AppleInterfaceStyle 2>/dev/null || true)" = "Dark" ]; then ok "다크 모드"; else bad "다크 모드 아님"; fi
else
  osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'
fi

# ── F2 Finder ──
dset NSGlobalDomain       AppleShowAllExtensions -bool   true                      # 확장자 모두 표시
dset com.apple.finder     AppleShowAllFiles      -bool   true                      # 숨김 파일 표시
dset com.apple.finder     ShowPathbar            -bool   true                      # 경로 막대
dset com.apple.finder     ShowStatusBar          -bool   true                      # 상태 막대
dset com.apple.finder     NewWindowTarget        -string "PfLo"                    # 새 창 위치: 지정 폴더
dset com.apple.finder     NewWindowTargetPath    -string "file://${HOME}/Downloads/"  # 지정 폴더 = 다운로드
dset com.apple.finder     FXDefaultSearchScope   -string "SCcf"                    # 검색 범위: 현재 폴더

# ── F3 Dock ──
dset com.apple.dock       autohide               -bool   true                      # 자동 숨기기
dset com.apple.dock       show-recents           -bool   false                     # 최근 앱 표시 끔

# ── F4 자동 수정 전부 끔 (코드·명령어를 바꿔 버림) ──
dset NSGlobalDomain       NSAutomaticSpellingCorrectionEnabled  -bool false
dset NSGlobalDomain       NSAutomaticCapitalizationEnabled      -bool false
dset NSGlobalDomain       NSAutomaticQuoteSubstitutionEnabled   -bool false
dset NSGlobalDomain       NSAutomaticDashSubstitutionEnabled    -bool false
dset NSGlobalDomain       NSAutomaticPeriodSubstitutionEnabled  -bool false

# ── F5 키 반복 빠르게 (로그아웃 후 적용) ──
dset NSGlobalDomain       KeyRepeat              -int    2
dset NSGlobalDomain       InitialKeyRepeat       -int    15

# ── F7 한글 입력 중에도 ₩ 대신 ` 입력 (로그아웃 후 적용) ──
KB="$HOME/Library/KeyBindings/DefaultKeyBinding.dict"
if [ "$MODE" = check ]; then
  if grep -q 'insertText:", "`"' "$KB" 2>/dev/null; then ok "백틱 키 바인딩"; else bad "백틱 키 바인딩 없음"; fi
else
  mkdir -p "$(dirname "$KB")"
  cat > "$KB" <<'EOF'
{
  "₩" = ("insertText:", "`");
}
EOF
fi

# ── F8 스크린샷을 파일로 남기지 않고 클립보드로만 ──
dset com.apple.screencapture target              -string "clipboard"

# ── F10 트랙패드 탭하여 클릭 끔 (마우스 사용) ──
dset com.apple.AppleMultitouchTrackpad                  Clicking -bool false
dset com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool false
dset -currentHost NSGlobalDomain com.apple.mouse.tapBehavior -int 0

# ── M1 저전력 모드: 배터리 사용 시만 ──
pset -b lowpowermode 1
pset -c lowpowermode 0

# ── M2 디스플레이 끄기: 배터리 2분 / 충전 중 5분 (화면이 꺼지면 잠든다) ──
pset -b displaysleep 2
pset -c displaysleep 5

# ── M5 네트워크 접근 시 깨우기 끔 ──
pset -c womp 0   # 배터리일 때는 원래 꺼져 있다

# ── M7 화면 보호기 안 씀 ──
dset -currentHost com.apple.screensaver idleTime -int 0

# ── A2 OrbStack을 로그인할 때 켠다 (재부팅 뒤 DB 컨테이너가 뜨게, dotfiles#36) ──
# OrbStack 자체 설정이다. 켜 두면 macOS 로그인 항목에 2.dev.kdrag0n.MacVirt로 나타난다(login-items.txt).
# 컨테이너가 다시 뜨는 것은 저장소마다의 restart 정책이다(maat#116).
if [ "$MODE" = check ]; then
  cur="$(orbctl config show 2>/dev/null | awk '$1 == "app.start_at_login:" {print $2}')"
  if [ "$cur" = true ]; then ok "OrbStack 로그인할 때 켜짐"; else bad "OrbStack 로그인할 때 안 켜짐 (${cur:-(없음)})"; fi
else
  orbctl config set app.start_at_login true
fi

if [ "$MODE" = check ]; then
  echo ""
  echo "틀림 ${fail}개"
  [ "$fail" -eq 0 ] || exit 1
else
  killall Finder Dock SystemUIServer 2>/dev/null || true
  echo ""
  echo "적용 끝. 키 반복과 백틱 키 바인딩은 로그아웃 후 다시 로그인해야 적용된다."
  echo "확인: bash macos-settings.sh check"
fi
