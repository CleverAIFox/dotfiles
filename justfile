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
# 모델·키 설정은 뒤에 `hermes setup`으로 직접 한다(체크리스트 H17).
# Hermes Agent CLI 설치(없을 때만)와 ~/dev 저장소 Skill 신뢰 등록
hermes:
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH="$HOME/.local/bin:$PATH"
    if ! command -v hermes >/dev/null; then
        curl -fsSL https://hermesagent.com/install.sh | bash -s -- --skip-setup
    fi
    for r in aind dotfiles maat vault; do
        d="$HOME/dev/$r"
        if [[ -d "$d/.git" ]]; then
            hermes skills trust "$d"
        else
            echo "건너뜀: $d 가 없습니다."
        fi
    done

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
