---
status: accepted
date: 2026-12-24
decision-makers: CleverAIFox
---

# Hermes Agent 설치 판 고정과 셸 rc 보호

## 맥락과 문제

`just hermes`는 `https://hermesagent.com/install.sh`를 받아 바로 실행했다. 이 주소는 늘 최신 스크립트를 주므로 실행할 때마다 다른 코드가 돌 수 있다. 또 설치 스크립트는 `~/.zshrc`와 `~/.zprofile`에 `~/.local/bin` PATH 줄이 없으면 덧붙인다. 이 파일들을 chezmoi로 관리하면 설치가 집 폴더를 원본과 어긋나게 만든다.

## 결정 동인

- 같은 레시피는 언제 돌려도 같은 코드를 실행해야 한다(보안).
- 집 폴더 파일은 chezmoi 원본과 같아야 한다(`chezmoi diff`가 비어야 한다).
- 쓰지 않는 구성 요소(브라우저, 컴퓨터 사용 드라이버)와 무인 업데이트는 받지 않는다.

## 고려한 선택지

- 최신 설치 스크립트를 그대로 실행
- 커밋 고정 URL + sha256 대조 + `--commit`으로 릴리스 커밋 설치
- 태그 고정(`--branch` 등)

## 결정

선택: "커밋 고정 URL + sha256 대조 + `--commit`". 이유: 태그는 서명되지 않아 옮겨질 수 있고, 커밋 해시와 체크섬은 실행하는 스크립트와 설치되는 코드를 모두 고정한다.

- rc 파일: 설치 스크립트에는 rc를 건드리지 않게 하는 옵션이 없다. 대신 스크립트는 PATH 줄이 이미 있으면 건너뛴다. 그래서 `home/dot_zshrc`·`home/dot_zprofile`에 그 줄을 먼저 두고, 레시피는 줄이 없으면 멈추며 설치 뒤 `chezmoi diff`로 rc가 바뀌지 않았는지 본다.
- 설치 옵션: `--skip-setup --skip-browser --skip-computer-use`.
- 업데이트: Hermes 본체는 새 판을 알리기만 한다. 플러그인은 게이트웨이가 기본으로 자동 적용하므로 `hermes plugins auto-update off`로 끈다.

### 결과

- 좋은 점: 설치가 재현되고, 스크립트가 바뀌면 체크섬 대조에서 멈춘다.
- 나쁜 점: 판을 올릴 때 커밋 해시와 sha256 두 값을 손으로 함께 바꿔야 한다.

### 확인 방법

`just hermes` 실행 중 `shasum -c`가 실패하거나 설치 뒤 `chezmoi diff`에 rc 차이가 있으면 레시피가 멈춘다.

## 추가 정보

- 설치 스크립트 옵션과 rc 처리: `scripts/install.sh`의 인자 처리와 `wire_shell_path` (v1.0.8, 커밋 `a6a7059`, 2026-12-24 확인)
- 본체 업데이트 확인은 읽기만 한다: `hermes_cli/source_check.py` 머리 주석 "No fetch, lock repair, or Git writes" (같은 커밋)
- 플러그인 자동 적용 기본값과 끄는 명령: `hermes_cli/plugins_cadence.py`, `hermes_cli/config_defaults.py` (같은 커밋)
- 근거 노트: [「Hermes Agent 설치」](https://github.com/CleverAIFox/vault/blob/main/60-sources/Hermes%20Agent%20%EC%84%A4%EC%B9%98.md)
- Refs #5
- 사용자 승인: 2026-12-27 (#38)

## 면접 한 문장

원격 설치 스크립트는 커밋 해시와 체크섬으로 고정하고, 스크립트가 고치려는 셸 설정은 미리 원본에 넣어 설치가 집 폴더를 흐트러뜨리지 않게 했다.
