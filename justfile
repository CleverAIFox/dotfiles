set positional-arguments

default:
    @just --list

# 클론 직후 한 번: 훅 설치
setup:
    pre-commit install

# 커밋 전 검사 전체 실행
check:
    pre-commit run --all-files

# 변경을 브랜치로 커밋하고 PR을 열어, CI 통과 시 자동 병합
# 예: just ship "docs: 원칙 7개 초안"
ship msg:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -z "$(git status --porcelain)" ]]; then
        echo "커밋할 변경이 없습니다."
        exit 1
    fi
    git status --short
    read -r -p "위 변경을 모두 커밋할까요? [y/N] " ok
    [[ "$ok" == "y" ]] || exit 1
    branch="work/$(date +%Y%m%d-%H%M%S)"
    git switch -c "$branch"
    git add -A
    if ! git commit -m "$1"; then
        echo "훅이 파일을 고쳤다면 다시 담아 한 번 더 커밋합니다."
        git add -A
        git commit -m "$1"
    fi
    git push -u origin "$branch"
    gh pr create --fill
    gh pr merge --auto --squash --delete-branch
    git switch main

# Renovate를 이 저장소에 바로 한 번 돌린다(대시보드 체크박스를 누른 뒤 등)
# Renovate는 aind 저장소의 워크플로가 돌린다.
renovate:
    #!/usr/bin/env bash
    set -euo pipefail
    src=$(sed -n 's/^_src_path: *//p' .copier-answers.yml)
    tpl=$(echo "$src" | sed -E 's#^https://github.com/##; s#\.git$##; s#/$##')
    repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
    gh workflow run renovate.yml -R "$tpl" -f repo="$repo"
    echo "$tpl 에서 $repo 대상 Renovate를 시작했습니다. 진행: gh run list -R $tpl --workflow renovate.yml --limit 1"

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
# 모델·키 설정은 뒤에 `hermes setup`으로 직접 한다(체크리스트 H17).
hermes_commit := "a6a705983d77be85fa50121eb5f7768f4f6c321d"  # v1.0.8
hermes_install_sha256 := "4ce214a9ab9b862c1c950f2fa7fc5cb7d8da4e62fae82e3f775e82ce8ed0265c"

# Hermes Agent CLI 설치(없을 때만, 판 고정), 플러그인 자동 업데이트 끄기, ~/dev 저장소 Skill 신뢰 등록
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
    hermes plugins auto-update off
    for r in aind dotfiles maat vault; do
        d="$HOME/dev/$r"
        if [[ -d "$d/.git" ]]; then
            hermes skills trust "$d"
        else
            echo "건너뜀: $d 가 없습니다."
        fi
    done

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

# 병합 뒤 main 최신화, 원격에서 지워진 로컬 브랜치 삭제
sync:
    #!/usr/bin/env bash
    set -euo pipefail
    git switch main
    git pull --ff-only
    git fetch --prune
    for b in $(git branch --format '%(refname:short) %(upstream:track)' | awk '$2 == "[gone]" {print $1}'); do
        git branch -D "$b"
    done
