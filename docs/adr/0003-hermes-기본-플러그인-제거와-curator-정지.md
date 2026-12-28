---
status: accepted
date: 2026-12-25
decision-makers: CleverAIFox
---

# Hermes 기본 플러그인 제거와 Skill 자동 정리 정지

## 맥락과 문제

Hermes v1.0.8 소스 설치는 끝에 카탈로그의 기본 플러그인 google, hermes-mobile-app-connector, qqbot, weixin을 깔고 켠다. 이 저장소는 그 기능들을 쓰지 않는다. 또 curator는 에이전트가 만든 Skill의 쓰임을 기록하고, 기본값으로 모델 없이 14일 안 쓴 Skill을 stale로 표시하고 30일 안 쓴 Skill을 보관 폴더로 옮긴다. 보조 모델로 Skill을 합치거나 고치는 단계(`curator.consolidate`)는 기본값이 꺼져 있다. 기본 플러그인과 curator의 정리 단계는 둘 다 기본으로 켜져 있고, 쓰지 않는 코드와 무인 변경을 집 폴더에 남긴다.

## 결정 동인

- 쓰지 않는 구성 요소와 무인 변경은 받지 않는다([ADR-0002](0002-hermes-판-고정.md)와 같은 원칙).
- 새 컴퓨터에서도 `just hermes` 한 번으로 같은 상태가 되고, 두 번 실행해도 실패하지 않아야 한다.

## 고려한 선택지

- 그대로 둔다
- `hermes plugins disable`로 끈다
- `hermes plugins remove`로 지운다

## 결정

선택: "`hermes plugins remove`로 지운다". 이유: 기본 플러그인은 집마다 한 번만 깔리고 config.yaml `_default_plugins_installed`에 기록되므로, 지운 뒤에는 업데이트가 다시 깔지 않는다. 끄기만 하면 코드가 집 폴더에 남는다.

- remove는 없는 플러그인에 실패하므로 레시피는 `~/.hermes/plugins/<이름>` 폴더가 있을 때만 지운다.
- curator는 `hermes curator pause`로 멈춘다. 이미 멈춘 상태에서 다시 실행해도 실패하지 않는다.

### 결과

- 좋은 점: 쓰지 않는 플러그인 코드가 없고, Skill이 사람 모르게 보관되지 않는다.
- 나쁜 점: 카탈로그가 새 기본 플러그인을 추가하면 CLI 시작 때 깔릴 수 있다. 그때는 목록에 이름을 더한다.

### 확인 방법

`just hermes` 뒤 `hermes plugins list`에 네 플러그인이 없고 `hermes curator status`가 `PAUSED`를 보인다. 2026-12-25 이 맥에서 세 번 실행해 모두 exit 0으로 확인했다.

## 추가 정보

- 기본 플러그인 설치 시점과 한 번만 까는 규칙: `hermes_cli/default_plugins.py` 모듈 설명 "a user who removes or disables a default plugin keeps that choice through every later update" (v1.0.8, 커밋 `a6a7059`)
- remove의 동작: `hermes_cli/plugins_cmd_remove.py` `cmd_remove` (같은 커밋)
- curator 명령: `hermes curator --help` (같은 판)
- 근거 노트: [「Hermes Agent 기본 플러그인과 curator」](https://github.com/CleverAIFox/vault/blob/main/60-sources/Hermes%20Agent%20%EA%B8%B0%EB%B3%B8%20%ED%94%8C%EB%9F%AC%EA%B7%B8%EC%9D%B8%EA%B3%BC%20curator.md)
- curator 기본 동작: v1.0.8 문서 원본 `apps/docs/content/en/user-guide/features/curator.md`(같은 커밋, 2026-12-28 확인). 맥락의 curator 설명을 이 문서에 맞게 고쳤다(#47). 결정은 그대로다. 기본 정리 단계도 사람 모르게 Skill을 옮기는 무인 변경이기 때문이다.
- 사용자 승인: 2026-12-27 (#38)

## 면접 한 문장

설치가 기본으로 까는 플러그인과 무인 Skill 정리는, 한 번 지우면 다시 깔리지 않는다는 소스 근거를 확인한 뒤 레시피에서 지우고 멈춰 새 컴퓨터에서도 같은 상태가 되게 했다.
