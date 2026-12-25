#!/bin/bash
# 맥 손 설정 확인 — mac-checklist.md의 H 항목을 기대값과 비교만 한다. 아무것도 바꾸지 않는다.
# 사용: bash macos/check-manual.sh
# 출력: OK(맞음) / 틀림(고칠 것) / 경고(공식 문서에 없는 방법이거나 H18처럼 나중에 넣어도 되는 항목이라 실패로 세지 않음) / 눈(명령으로 못 보는 항목, 화면에서 확인)
# 끝 상태: 틀림이 0개면 0. 경고와 눈은 끝 상태에 넣지 않는다.

set -uo pipefail
fail=0
warns=0
ok()  { echo "OK   $*"; }
bad() { echo "틀림 $*"; fail=$((fail+1)); }
warn() { echo "경고 $*"; warns=$((warns+1)); }
eye() { echo "눈   $*"; }
chk() { local id="$1" msg="$2"; shift 2; if "$@" >/dev/null 2>&1; then ok "$id $msg"; else bad "$id $msg"; fi; }

VERIFIED_MAJOR=27
cur="$(sw_vers -productVersion)"
if [ "${cur%%.*}" = "$VERIFIED_MAJOR" ]; then ok "H0 macOS $cur (검증한 판 $VERIFIED_MAJOR.x)"; else bad "H0 macOS $cur — 검증한 판 $VERIFIED_MAJOR.x와 다름. 체크리스트의 '판이 바뀌었을 때' 절차를 따른다"; fi

# H1: 공식 확인 방법이 없다. macOS 27에서 MobileMeAccounts가 없어졌고, 남은 단서(com.apple.cloud.quota의 altDSID)는 문서에 없다.
eye "H1  Apple 계정에 로그인돼 있는지"
chk H2  "FileVault 켜짐"               bash -c 'fdesetup status | grep -q "FileVault is On"'
chk H3  "Touch ID 지문 1개 이상"        bash -c 'bioutil -c | grep -Eq "[1-9][0-9]* biometric"'
chk H4  "잠자기·화면 보호기 후 즉시 암호" bash -c 'sysadminctl -screenLock status 2>&1 | grep -q "screenLock delay is immediate"'
# H5: nvram의 fmm-mobileme-token-FMM은 나의 Mac 찾기를 켜면 생기는 토큰이다(공식 문서에 없음). 꺼져 있어야 한다(사용자 결정).
if ! nvram -p >/dev/null 2>&1; then
    warn "H5  나의 Mac 찾기 — nvram을 읽지 못함. 화면에서 확인"
elif nvram fmm-mobileme-token-FMM >/dev/null 2>&1; then
    warn "H5  나의 Mac 찾기 — nvram 토큰이 있어 켜져 있을 수 있음. 화면에서 확인"
else
    ok "H5  나의 Mac 찾기 꺼짐(nvram 토큰 없음, 비공식 확인)"
fi
# H6: powerd 충전 정책(공식 문서에 없음)의 manualChargeLimit 정책이 soclimit 80인지 본다.
h6="$(python3 -I - <<'PY' 2>/dev/null
import plistlib
d = plistlib.load(open("/Library/Preferences/com.apple.powerd.charging.plist", "rb"))
o = plistlib.loads(d["policies"])["$objects"]
for x in o:
    if isinstance(x, dict) and "soclimit" in x and o[x["reason"].data] == "manualChargeLimit":
        print(x["soclimit"])
PY
)"
case "$h6" in
    80) ok "H6  충전 한도 80%(비공식 확인)" ;;
    "") warn "H6  충전 한도 — 값을 읽지 못함. 화면에서 확인" ;;
    *)  warn "H6  충전 한도가 80%가 아님(${h6}%). 화면에서 확인" ;;
esac
chk H7  "자동 업데이트 확인 켜짐"        bash -c 'softwareupdate --schedule | grep -q "turned on"'
# 다운로드, macOS 업데이트 설치, 보안 응답 및 시스템 파일 설치(CriticalUpdateInstall·ConfigDataInstall)
chk H7  "자동 업데이트 다운로드·설치·보안 응답 켜짐" bash -c 'for k in AutomaticDownload AutomaticallyInstallMacOSUpdates CriticalUpdateInstall ConfigDataInstall; do [ "$(defaults read /Library/Preferences/com.apple.SoftwareUpdate $k)" = 1 ] || exit 1; done'
chk H8  "한국어 2벌식 입력 소스"         bash -c 'defaults read com.apple.HIToolbox AppleEnabledInputSources | grep -q 2SetKorean'
# H9: 전체 디스크 접근 목록(TCC.db)을 읽으려면 터미널에 전체 디스크 접근을 줘야 한다. H9가 막는 바로 그 권한이라 화면에서 본다.
eye "H9  개인정보 보호 > 전체 디스크 접근 목록에 아무 앱도 없는지"
chk H10 "Microsoft Office 설치"        test -d "/Applications/Microsoft Word.app"
chk H11 "gh 로그인"                    gh auth status
chk H12 "claude 로그인"                bash -c 'claude auth status | grep -Eq "\"loggedIn\": *true"'
chk H13 "AWS 로그인 세션 유효"          aws sts get-caller-identity   # 출력은 버린다(계정 번호를 남기지 않음)
chk H14 "SIP 켜짐"                     bash -c 'csrutil status | grep -q enabled'
chk H15 "Gatekeeper 켜짐"              bash -c 'spctl --status | grep -q "assessments enabled"'
# H16: 로그인·백그라운드 항목 중 "켜짐+허용"인 것이 허용 목록(login-items.txt)에 있는지 본다.
#      Spotlight·Quick Look·Dock 확장은 로그인 항목이 아니라 뺀다.
allow="$(dirname "$0")/login-items.txt"
extra="$(sfltool dumpbtm 2>/dev/null | awk -v uid="Records for UID $(id -u) " '
    index($0, "Records for UID") { f = index($0, uid) > 0 }
    !f { next }
    /^ *Type:/        { t = $0 }
    /^ *Disposition:/ { d = $0 }
    /^ *Identifier:/  { sub(/^ *Identifier: /, ""); if (d ~ /enabled, allowed/ && t !~ /spotlight|quicklook|dock tile/) print }' \
    | sort -u | comm -23 - <(grep -v '^#' "$allow" | sort -u))"
if [ -z "$extra" ]; then ok "H16 로그인 항목이 허용 목록 안"; else bad "H16 허용 목록 밖 로그인 항목: $(echo $extra)"; fi
# H18: 키체인에 kterm-api 항목이 있는지만 본다. -g·-w를 주지 않아 값은 읽지 않고, 출력도 버린다.
if security find-generic-password -s kterm-api >/dev/null 2>&1; then
    ok "H18 키체인에 kterm-api 있음"
else
    warn "H18 키체인에 kterm-api 없음. 넣기: security add-generic-password -a \"\$USER\" -s kterm-api -w"
fi

echo ""
echo "틀림 ${fail}개, 경고 ${warns}개"
[ "$fail" -eq 0 ]
