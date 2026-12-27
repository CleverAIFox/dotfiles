# Hermes 자료 탐색 과제와 정답 (2026-12-27 1차 출처로 확인)

## T1 공식 문서 찾기
과제: Claude Code 공식 문서에서, MCP 서버를 모든 프로젝트에서 쓰도록 사용자 범위로 추가하는 명령과, 그 설정이 저장되는 파일 경로를 찾아라. 답마다 근거가 된 공식 문서 URL을 붙여라.
정답:
- 명령: `claude mcp add --scope user ...` (예: `claude mcp add --transport http hubspot --scope user https://mcp.hubspot.com/anthropic`)
- 저장 파일: `~/.claude.json`
- 출처: https://code.claude.com/docs/en/mcp

## T2 논문 찾기
과제: '검색 증강 생성(Retrieval-Augmented Generation, RAG)'이라는 이름을 처음 쓴 논문의 제목, 제1저자, 발표 학회와 연도, arXiv 번호를 찾아라. 출처 URL을 붙여라.
정답:
- 제목: Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks
- 제1저자: Patrick Lewis (공저자 12명, 마지막 Douwe Kiela)
- 학회: NeurIPS 2020
- arXiv: 2005.11401 (v1 2020-05-22)
- 출처: https://arxiv.org/abs/2005.11401

## T3 법제처 자료 찾기
과제: 「개인정보 보호법」에서 개인정보처리자가 개인정보 유출등을 알게 되었을 때 정보주체에게 알려야 하는 사항을 정한 조문 번호와, 알려야 하는 사항을 모두 찾아라. 법제처 자료를 근거로 출처를 붙여라.
정답 (시행 2026. 9. 11. 기준):
- 제34조(개인정보 유출등의 통지ㆍ신고) 제1항, 7개 호
  1. 유출등이 된 개인정보의 항목
  2. 유출등이 된 시점과 그 경위
  3. 피해를 최소화하기 위하여 정보주체가 할 수 있는 방법 등에 관한 구체적인 정보
  4. 개인정보처리자의 대응조치 및 피해 구제절차
  5. 피해 신고 등을 접수할 수 있는 담당부서 및 연락처
  6. 제39조 손해배상·제39조의2 법정손해배상 청구 및 제43조 분쟁조정 등 법적 권리와 행사 방법 등에 관한 정보 (2026. 3. 10. 개정으로 추가)
  7. 그 밖에 대통령령으로 정하는 사항
- 출처: https://www.law.go.kr/법령/개인정보%20보호법/제34조
