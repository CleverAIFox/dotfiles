---
status: accepted
date: 2026-12-27
decision-makers: CleverAIFox
---

# Hermes(로컬 gemma4:12b)를 짧은 자료 탐색과 개선 제안 비교에만 쓰기

## 맥락과 문제

Hermes Agent research 프로필을 로컬 gemma4:12b(Ollama)로 돌려 자료 탐색용으로 시험했다(#33). 쓸지 그만둘지, 쓴다면 어디까지 맡길지 정해야 한다. 측정은 [분석 노트](../analysis/2026-12-27-hermes-gemma4-속도와-탐색.md)에 있다.

## 결정 동인

- 답이 맞고 출처가 진짜여야 한다.
- 끝나지 않는 작업이 맥과 다른 일을 막지 않아야 한다.
- 저장소(`~/dev`)를 바꾸지 못해야 한다.
- Skill은 사람이 승인한 변경만 남아야 한다.
- 비용이 없고 자료가 맥 밖으로 나가지 않는다(로컬 모델).

## 고려한 선택지

- 그만 쓴다
- 지금 그대로 모든 일에 쓴다
- 도구로 찾는 짧은 자료 탐색과 개선 제안 비교에만 쓰고, 긴 문서 분석과 생각 켠 직접 호출에는 쓰지 않는다

## 결정

선택: "도구로 찾는 짧은 자료 탐색과 개선 제안 비교에만 쓴다"(사용자 승인, 2026-12-27, #38). 이유: 탐색 과제 셋이 모두 3분 6초 안에 끝났고, 법제처 과제와 논문 과제는 정답이었다. `~/dev` 쓰기는 막혀 있었다. 반면 긴 입력(4,264토큰)의 조례 대조를 생각 켜고 시키면 temperature 0에서는 5번 모두 생각 안에서 무한 반복했다. Gemma 4 권장 설정(temperature 1.0, top_p 0.95, top_k 64)에서는 5번 모두 끝났지만, 전체 시간이 1분 53초에서 9분 32초까지 벌어졌고 뒤로 갈수록 느려졌으며(초당 27.8 → 19.2토큰), 답의 정확도는 채점하지 않았다. 공식 문서 과제는 내용은 맞았지만 출처로 블로그를 붙였다.

- 맡기는 일: law-mcp와 웹 검색으로 사실 하나를 찾고 출처를 붙이는 일. 그리고 aind 0.11.0의 개선 제안 비교(CleverAIFox/aind#115)에서 Claude와 같은 기록을 받아 제안을 내는 일.
- 빼는 조건: 개선 제안 비교에서 사용자가 Hermes의 제안을 고르지 않으면(비교에서 지면) 그 역할에서 뺀다. 지우지는 않고 짧은 자료 탐색은 그대로 둔다.
- 맡기지 않는 일: 긴 문서를 비교·분석하는 일. 걸리는 시간을 미리 알 수 없고 답의 품질을 확인하지 않았다. 이 일을 로컬 모델로 해야 하면 생각을 끄고 돌린다(생각 끔 5번은 모두 65초 안에 끝났다). 생각을 켜야 하면 권장 설정을 쓰고 temperature 0은 쓰지 않는다.
- 출처 확인: Hermes가 붙인 출처는 부른 쪽이 1차 출처인지 확인한다. 공식 문서를 요구한 과제에서 블로그를 붙인 사례가 있다.
- Skill 변경 승인: 모든 프로필에서 `skills.write_approval`을 켜고 `just hermes`가 늘 켠다. 켜면 `skill_manage` 도구의 Skill 쓰기(만들기·고치기·지우기)는 바로 반영되지 않고 `~/.hermes/pending/skills/`에 쌓이며, `/skills pending`·`/skills diff`로 보고 `/skills approve`·`/skills reject`로 정한다. 한계: 공식 문서에 따르면 이 승인은 일반 파일 도구나 터미널로 Skill 파일을 직접 고치는 것은 막지 못한다. 소스(`approval/write_approval.py` 모듈 설명)도 `write_file`/`patch`는 이 승인을 보지 않는다고 적는다. 그래서 Skill이 바뀌지 않았다는 보장은 승인 기능이 아니라 Skill 폴더의 변경을 따로 보는 데서 얻어야 한다(방법은 「확인 필요」).
- 반복 감지: Hermes나 Ollama를 무인으로 부르는 곳은 시간 상한만 믿지 않고 같은 문장·같은 도구 부름의 반복을 감지해 끊는다. 무한 반복한 회차는 토큰을 초당 21~27개씩 계속 냈다. 거꾸로 정상으로 끝난 생각 켬 회차도 9분 32초까지 걸려, 시간 상한을 짧게 잡으면 정상 회차를 끊는다.

옛것은 어떻게?: 2. Skill 변경 승인은 이 맥의 모든 프로필에서 지금 켰다(2026-12-27). 4. 새로 Hermes를 부르는 곳을 만들거나 고칠 때 이 범위를 따른다. 지금 Hermes를 무인으로 부르는 곳은 이 저장소에 없다.

### 결과

- 좋은 점: 비용 없이 로컬에서 출처 붙은 사실 확인을 맡길 수 있다. 저장소는 바뀌지 않는다. Skill 도구로 하는 변경은 사람이 승인해야 남는다.
- 나쁜 점: 긴 문서 분석은 여전히 다른 모델이나 사람이 한다. 쌓인 Skill 변경을 사람이 검토해야 하고, 파일 도구·터미널을 거친 변경은 승인을 거치지 않는다. 탐색 과제 때 Ollama가 맥 메모리 24 GB 가운데 약 17 GB를 써 다른 큰 작업과 함께 돌리기 어렵다.

### 확인 방법

`caffeinate -i python3 -I scripts/hermes-bench/bench.py`로 다시 재고 분석 노트의 표와 비교한다. 모델이나 Hermes 판을 바꿀 때 다시 잰다. `just hermes` 뒤 `hermes config get skills.write_approval`과 `hermes -p research config get skills.write_approval`이 `true`를 보인다(2026-12-27 이 맥에서 확인). 개선 제안 비교 결과와 사용자의 선택은 aind#115의 분석 노트에서 본다.

## 선택지별 장단점

### 그만 쓴다

- 좋은 점: 메모리와 관리할 것이 준다.
- 나쁜 점: 이번에 맞힌 법제처·논문 탐색을 무료·로컬로 할 수단이 없어진다.

### 지금 그대로 모든 일에 쓴다

- 좋은 점: 설정을 바꿀 것이 없다.
- 나쁜 점: 긴 문서 분석에서 끝나지 않는 작업이 생긴다(temperature 0에서 5번 중 5번). 권장 설정에서 끝나더라도 시간이 1분 53초~9분 32초로 들쭉날쭉하다.

## 추가 정보

- 측정과 한계: [docs/analysis/2026-12-27-hermes-gemma4-속도와-탐색.md](../analysis/2026-12-27-hermes-gemma4-속도와-탐색.md)
- 판 고정: [ADR-0002](0002-hermes-판-고정.md). 기본 플러그인과 curator: [ADR-0003](0003-hermes-기본-플러그인-제거와-curator-정지.md)
- Skill 변경 승인과 그 한계: [Hermes Skills 문서](https://hermesagent.com/docs/user-guide/features/skills) "Gating agent skill writes (`skills.write_approval`)" 절 "It doesn't cover direct edits of skill files by the generic file tools or the terminal." (2026-12-27 확인). 소스: `approval/write_approval.py` (v1.0.8, 커밋 `a6a7059`)
- 개선 제안 비교: CleverAIFox/aind#115
- Gemma 4 권장 설정: https://ai.google.dev/gemma/docs/core/model_card_4 (#33 댓글에서 사용자가 근거로 듦, 2026-12-27)
- 근거 노트: [「Hermes Agent Skills」](https://github.com/CleverAIFox/vault/blob/main/60-sources/Hermes%20Agent%20Skills.md). Gemma 4 권장 설정: [「Gemma 4 모델 카드(Google)」](https://github.com/CleverAIFox/vault/blob/main/60-sources/Gemma%204%20%EB%AA%A8%EB%8D%B8%20%EC%B9%B4%EB%93%9C%28Google%29.md)
- Refs #33, #38

## 면접 한 문장

로컬 모델 에이전트를 시간 상한 없이 끝까지 재어 보니 도구로 찾는 짧은 탐색은 맞고 빨랐지만 생각 켠 긴 분석은 temperature 0에서 매번 무한 반복하고 권장 설정에서도 시간이 다섯 배까지 벌어져, 탐색과 개선 제안 비교에만 쓰되 비교에서 지면 빼고, Skill 변경은 승인 뒤에만 남게 했다.
