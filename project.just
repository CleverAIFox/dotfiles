# 이 저장소만의 레시피. justfile 끝의 import? 'project.just'로 읽힌다.

# 설치 방법: https://hermesagent.com/docs/getting-started/installation
# 신뢰 등록: https://hermesagent.com/docs/user-guide/features/skills ("Trusting a project")
# 판 고정: 설치 스크립트는 커밋 고정 URL에서 받아 sha256을 대조하고, --commit으로 릴리스 커밋을 설치한다.
# 판을 올릴 때는 아래 두 값을 함께 바꾼다(태그는 서명되지 않아 커밋 해시로 고정한다).
# rc: 설치 스크립트는 ~/.zshrc·~/.zprofile에 ~/.local/bin PATH 줄이 없으면 덧붙인다. 끄는 옵션은 없다.
#     chezmoi가 관리하는 두 파일에 그 줄을 먼저 두어 스크립트가 건너뛰게 한다.
# 브라우저(Chromium)와 컴퓨터 사용 드라이버는 받지 않는다(--skip-browser, --skip-computer-use).
# 자동 업데이트: Hermes 본체는 새 판이 있다고 알리기만 하고 `hermes update`를 직접 해야 바뀐다
#     (hermes_cli/source_check.py: "No fetch, lock repair, or Git writes").
#     플러그인은 게이트웨이가 기본으로 자동 적용하므로 `hermes plugins auto-update off`로 끈다.
# 기본 플러그인: 소스 설치가 끝에 카탈로그 기본 플러그인을 깔고 config.yaml `_default_plugins_installed`에
#     기록한다. 기록된 플러그인은 다시 깔지 않으므로 `hermes plugins remove`로 지우면 그대로 남는다
#     (hermes_cli/default_plugins.py 모듈 설명). remove는 없는 플러그인에 실패하므로 폴더가 있을 때만 지운다.
# Skill 자동 정리(curator)는 `hermes curator pause`로 멈춘다. 결정: docs/adr/0003-hermes-기본-플러그인-제거와-curator-정지.md
# Skill 변경 승인: skills.write_approval을 기본 프로필과 ~/.hermes/profiles/의 모든 프로필에서 켠다.
#     프로필마다 config.yaml이 따로 있다. 결정과 한계: docs/adr/0004-hermes-자료-탐색-범위-한정.md
# 모델·키 설정은 뒤에 `hermes setup`으로 직접 한다(체크리스트 H17).
hermes_commit := "a6a705983d77be85fa50121eb5f7768f4f6c321d"  # v1.0.8
hermes_install_sha256 := "4ce214a9ab9b862c1c950f2fa7fc5cb7d8da4e62fae82e3f775e82ce8ed0265c"
hermes_unwanted_plugins := "google hermes-mobile-app-connector qqbot weixin"

# Hermes Agent CLI 설치(없을 때만, 판 고정), 기본 플러그인 일부 제거, 플러그인 자동 업데이트·Skill 자동 정리 끄기, Skill 변경 승인 켜기, ~/dev 저장소 Skill 신뢰 등록
hermes:
    #!/usr/bin/env bash
    set -euo pipefail
    re='^[[:space:]]*([^#[:space:]].*)?PATH=.*\.local/bin'
    for rc in "$HOME/.zshrc" "$HOME/.zprofile"; do
        grep -Eq "$re" "$rc" 2>/dev/null || { echo "$rc 에 ~/.local/bin PATH 줄이 없습니다. chezmoi apply를 먼저 하세요."; exit 1; }
    done
    export PATH="$HOME/.local/bin:$PATH"
    if ! command -v hermes >/dev/null; then
        tmp="$(mktemp)"
        trap 'rm -f "$tmp"' EXIT
        curl -fsSL "https://raw.githubusercontent.com/NousResearch/hermes-agent/{{hermes_commit}}/scripts/install.sh" -o "$tmp"
        echo "{{hermes_install_sha256}}  $tmp" | shasum -a 256 -c -
        bash "$tmp" --commit "{{hermes_commit}}" --skip-setup --skip-browser --skip-computer-use
        [[ -z "$(chezmoi diff "$HOME/.zshrc" "$HOME/.zprofile")" ]] || { echo "설치가 rc 파일을 바꿨습니다. chezmoi diff를 확인하세요."; exit 1; }
    fi
    for p in {{hermes_unwanted_plugins}}; do
        if [[ -e "${HERMES_HOME:-$HOME/.hermes}/plugins/$p" ]]; then
            hermes plugins remove "$p"
        fi
    done
    hermes plugins auto-update off
    hermes curator pause
    hermes config set skills.write_approval true
    for d in "${HERMES_HOME:-$HOME/.hermes}"/profiles/*/; do
        if [[ -f "$d/config.yaml" ]]; then
            hermes -p "$(basename "$d")" config set skills.write_approval true
        fi
    done
    for r in aind dotfiles maat ptah vault; do
        d="$HOME/dev/$r"
        if [[ -d "$d/.git" ]]; then
            hermes skills trust "$d"
        else
            echo "건너뜀: $d 가 없습니다."
        fi
    done

# macos/models.txt의 로컬 모델 받기(없는 것만). 서버가 꺼져 있으면 받는 동안만 켠다
models:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! ollama list >/dev/null 2>&1; then
        ollama serve >/dev/null 2>&1 &
        trap 'kill %1' EXIT
        for _ in $(seq 1 30); do ollama list >/dev/null 2>&1 && break; sleep 1; done
    fi
    have="$(ollama list | awk 'NR > 1 {print $1}')"
    while read -r model _ <&3; do
        case "$model" in ''|'#'*) continue ;; esac
        if grep -qxF "$model" <<<"$have"; then
            echo "있음: $model"
        else
            ollama pull "$model"
        fi
    done 3< macos/models.txt

# Claude Code에 법제처 law-mcp를 사용자 범위로 연결한다(없을 때만). 근거: CleverAIFox/vault#38
law-mcp:
    #!/usr/bin/env bash
    set -euo pipefail
    if claude mcp get law-mcp >/dev/null 2>&1; then
        echo "law-mcp가 이미 연결돼 있습니다."
    else
        claude mcp add --scope user --transport http law-mcp https://www.law.go.kr/lawmcp
    fi

# 맥 끝 판정: check-manual.sh가 틀림 0개이고 H1·H9를 화면에서 확인했으면 #4의 맥 체크박스를 체크한다
check-mac:
    #!/usr/bin/env bash
    set -euo pipefail
    bash macos/check-manual.sh || { echo "틀림이 있어 #4를 체크하지 않습니다."; exit 1; }
    read -r -p "H1(Apple 계정 로그인)과 H9(전체 디스크 접근 목록이 빔)를 화면에서 확인했나요? [y/N] " ok
    [[ "$ok" == "y" ]] || { echo "#4를 체크하지 않습니다."; exit 1; }
    box="지금 맥에서 \`bash macos/check-manual.sh\` 실행"
    body="$(gh issue view 4 --json body --jq .body)"
    new="${body/"- [ ] $box"/"- [x] $box"}"
    if [[ "$new" == "$body" ]]; then
        echo "#4의 맥 체크박스가 이미 체크돼 있거나 찾지 못했습니다."
    else
        gh issue edit 4 --body "$new" >/dev/null
        echo "#4의 맥 체크박스를 체크했습니다."
    fi
