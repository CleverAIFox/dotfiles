#!/bin/bash
# home/dot_claude/modify_settings.json.tmpl 시험: instructionFiles만 고정하고 다른 키는 보존하는가.
set -euo pipefail
script="$(dirname "$0")/../home/dot_claude/modify_settings.json.tmpl"
key='.pluginConfigs["cc-plugin-agents-md@builtin"].options.instructionFiles'
fail=0
ok()  { echo "OK   $1"; }
bad() { echo "틀림 $1"; fail=1; }

# 1. 파일이 없을 때(빈 입력): 키만 생긴다.
out="$(printf '' | bash "$script")"
[[ "$(jq -r "$key" <<<"$out")" == claude-md-or-agents-md && "$(jq -c 'del(.pluginConfigs)' <<<"$out")" == '{}' ]] \
    && ok "빈 입력" || bad "빈 입력: $out"

# 2. 다른 키, 같은 플러그인의 다른 옵션, 다른 플러그인 설정이 보존되고 순서도 그대로다.
in='{"theme":"dark","permissions":{"allow":["Bash(ls:*)"]},"pluginConfigs":{"other@x":{"options":{"a":1}},"cc-plugin-agents-md@builtin":{"enabled":true,"options":{"instructionFiles":"agents-md","extra":"k"}}},"model":"opus"}'
out="$(printf '%s' "$in" | bash "$script")"
[[ "$(jq -r "$key" <<<"$out")" == claude-md-or-agents-md ]] && ok "값 고정" || bad "값 고정: $out"
[[ "$(jq -cS "del($key)" <<<"$out")" == "$(jq -cS "del($key)" <<<"$in")" ]] && ok "다른 키 보존" || bad "다른 키 보존: $out"
[[ "$(jq -c 'keys_unsorted' <<<"$out")" == '["theme","permissions","pluginConfigs","model"]' ]] && ok "키 순서 보존" || bad "키 순서: $out"

# 3. 이미 맞으면 입력을 한 글자도 바꾸지 않는다.
in=$'{\n    "theme": "auto",\n    "pluginConfigs": {"cc-plugin-agents-md@builtin": {"options": {"instructionFiles": "claude-md-or-agents-md"}}}\n}\n'
out="$(printf '%s' "$in" | bash "$script"; printf x)"
[[ "${out%x}" == "$in" ]] && ok "이미 맞으면 그대로" || bad "이미 맞으면 그대로"

# 4. JSON이 깨져 있으면 실패한다(덮어쓰지 않는다).
if printf '{"theme":' | bash "$script" >/dev/null 2>&1; then bad "깨진 JSON 거부"; else ok "깨진 JSON 거부"; fi

exit "$fail"
