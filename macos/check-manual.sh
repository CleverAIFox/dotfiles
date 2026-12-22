#!/bin/bash
# 맥 손 설정 확인 — mac-checklist.md의 H 항목을 기대값과 비교만 한다. 아무것도 바꾸지 않는다.
# 사용: bash macos/check-manual.sh
# 출력: OK(맞음) / 틀림(고칠 것) / 눈(명령으로 못 보는 항목, 화면에서 확인)
# "실기 검증 전" 표시가 붙은 줄은 출처 문서로만 확인했다. 첫 실행에서 결과가 이상하면 그 줄을 고친다.

set -uo pipefail
fail=0
ok()  { echo "OK   $*"; }
bad() { echo "틀림 $*"; fail=$((fail+1)); }
eye() { echo "눈   $*"; }
chk() { local id="$1" msg="$2"; shift 2; if "$@" >/dev/null 2>&1; then ok "$id $msg"; else bad "$id $msg"; fi; }

VERIFIED_MAJOR=27
cur="$(sw_vers -productVersion)"
if [ "${cur%%.*}" = "$VERIFIED_MAJOR" ]; then ok "H0 macOS $cur (검증한 판 $VERIFIED_MAJOR.x)"; else bad "H0 macOS $cur — 검증한 판 $VERIFIED_MAJOR.x와 다름. 체크리스트의 '판이 바뀌었을 때' 절차를 따른다"; fi

chk H1  "Apple 계정 로그인"            bash -c 'defaults read MobileMeAccounts Accounts | grep -q AccountID'   # 실기 검증 전
chk H2  "FileVault 켜짐"               bash -c 'fdesetup status | grep -q "FileVault is On"'
chk H3  "Touch ID 지문 1개 이상"        bash -c 'bioutil -c | grep -Eq "[1-9][0-9]* biometric"'            # 실기 검증 전
chk H4  "잠자기·화면 보호기 후 즉시 암호" bash -c 'sysadminctl -screenLock status 2>&1 | grep -q "screenLock delay is immediate"'
chk H5  "나의 Mac 찾기 켜짐"            nvram fmm-mobileme-token-FMM                                       # 실기 검증 전
eye "H6  충전 한도 80% — 메뉴 막대 배터리에 '한도까지 충전됨'이 보이는지"
chk H7  "자동 업데이트(보안 응답·시스템 파일)" bash -c 'for k in AutomaticCheckEnabled AutomaticDownload CriticalUpdateInstall ConfigDataInstall; do [ "$(defaults read /Library/Preferences/com.apple.SoftwareUpdate $k)" = 1 ] || exit 1; done'  # 실기 검증 전
chk H8  "한국어 2벌식 입력 소스"         bash -c 'defaults read com.apple.HIToolbox AppleEnabledInputSources | grep -q 2SetKorean'
eye "H9  개인정보 보호 > 전체 디스크 접근 목록에 터미널·에디터가 없는지"
chk H10 "Microsoft Office 설치"        test -d "/Applications/Microsoft Word.app"
chk H11 "gh 로그인"                    gh auth status
eye "H12 터미널에서 claude 실행 시 로그인을 다시 묻지 않는지"
chk H13 "AWS 로그인 세션 유효"          aws sts get-caller-identity   # 출력은 버린다(계정 번호를 남기지 않음)
chk H14 "SIP 켜짐"                     bash -c 'csrutil status | grep -q enabled'
chk H15 "Gatekeeper 켜짐"              bash -c 'spctl --status | grep -q "assessments enabled"'
eye "H16 로그인 항목에 쓰는 앱만 남았는지"

echo ""
echo "틀림 ${fail}개"
[ "$fail" -eq 0 ]
