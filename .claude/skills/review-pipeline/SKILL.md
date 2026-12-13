---
name: review-pipeline
description: 작업 완료 후 셀프 리뷰 → PR → AI 리뷰(gemini/codex) → 댓글 반영을 한 사이클로 실행한다. 코드 작업이 끝나 머지 전 리뷰 게이트를 통과시킬 때 사용.
---

# review-pipeline

작업이 끝난 코드를 머지하기 전에 **두 단계 리뷰 게이트**(셀프 + AI 리뷰)를 순서대로 통과시킨다.
AI 리뷰는 `gemini`·`codex` 중 선택한 리뷰어(둘 다 / 하나만)가 수행한다.

## 언제 쓰나

- 코드 변경을 마치고 사람이 머지하기 직전.
- 사용자가 "리뷰 돌려줘 / PR 올리고 리뷰 받아줘 / review-pipeline" 이라고 할 때.

## 전제

- `scripts/check-prereqs.sh` 가 통과해야 한다 (`git`·`gh` + 리뷰어 CLI gemini/codex 중 최소 1개).
- 현재 브랜치가 작업 브랜치여야 한다. 기본 브랜치(main 등)에서는 먼저 브랜치를 판다.
- 리뷰어는 `REVIEWERS` 로 고른다. 사용자가 조합을 지정하지 않았으면 먼저 물어본다
  (예: "gemini+codex / gemini / codex 중 무엇으로 리뷰할까요?"). 기본값은 `gemini`.

## 절차 (순서대로, 각 단계 증거 확인)

### 1. 사전조건 점검
```bash
./scripts/check-prereqs.sh
```
실패하면 중단하고 사용자에게 안내한다.

### 2. 셀프 리뷰
- 변경 diff를 직접 읽고 검토한다. `/code-review` 스킬이 있으면 그것을 쓴다.
- Critical·High 지적은 **PR 생성 전에** 고친다.
- 변경 요약을 1~2문장으로 정리한다(결론 먼저).

### 3. PR 생성
```bash
gh pr create --fill
```
- 이미 PR이 있으면 건너뛰고 `gh pr view` 로 확인만 한다.
- 커밋되지 않은 변경이 있으면 먼저 커밋한다(커밋 메시지는 `<type>: <설명>` 형식).

### 4. AI 리뷰 게시 (gemini / codex)
```bash
# 조합 선택 (둘 다 / 하나만)
REVIEWERS="gemini codex" ./scripts/review.sh      # 둘 다
REVIEWERS=gemini          ./scripts/review.sh      # gemini만
REVIEWERS=codex           ./scripts/review.sh      # codex만
```
- `origin/<base>...HEAD` diff를 각 리뷰어가 `GEMINI.md`(단일 기준)로 리뷰하고, **리뷰어별 별도 PR 댓글**로 올린다.
- 게시 전에 결과만 보려면 앞에 `DRY_RUN=1` 을 붙인다.
- 하위호환 래퍼: `./scripts/gemini-review.sh`, `./scripts/codex-review.sh`.

### 5. 리뷰 댓글 확인
```bash
gh pr view --comments
```
- 방금 올라온 리뷰어별(Gemini/Codex) 리뷰 댓글을 읽는다. 둘 다 돌렸으면 양쪽 지적을 합쳐서 본다.

### 6. 지적사항 반영 (1 사이클)
- 🔴 Critical·🟠 High 는 **반드시** 반영한다.
- 🟡 Medium 은 가능하면 반영한다.
- 수정 후 커밋·푸시하면 PR이 갱신된다.
- 이 스킬은 **한 사이클**만 돈다. 추가 라운드가 필요하면 다시 호출한다.

## 완료 보고 (증거 기반)

끝났다고 말하기 전에 아래를 포함한다:
- PR 링크 (`gh pr view --json url -q .url`)
- 사용한 리뷰어(gemini/codex)와 각 리뷰의 심각도별 건수
- 반영한 항목 / 반영하지 않은 항목과 그 이유

"아마 될 것" 같은 추측성 완료 선언은 금지한다. 실행 결과로 말한다.

## 주의

- 이 스킬은 **머지하지 않는다.** 머지는 사람이 결정한다.
- 리뷰어(gemini/codex) 응답이 비면 해당 CLI 인증 문제일 가능성이 높다 → `scripts/check-prereqs.sh` 로 확인.
