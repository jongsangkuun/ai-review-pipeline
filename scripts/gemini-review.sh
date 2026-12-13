#!/usr/bin/env bash
#
# gemini-review.sh — 현재 PR의 diff를 로컬 gemini CLI로 리뷰하고
#                    그 결과를 gh로 PR 댓글에 게시한다.
#
# 사용법:
#   ./scripts/gemini-review.sh [BASE_BRANCH]
#
#   BASE_BRANCH 생략 시 PR의 baseRefName을 gh에서 조회하고,
#   그마저 없으면 origin의 기본 브랜치를 사용한다.
#
# 환경변수:
#   DRY_RUN=1   PR에 게시하지 않고 리뷰 결과를 표준출력으로만 보여준다.

set -euo pipefail

# ── 출력 헬퍼 ────────────────────────────────────────────────
log()  { printf '\033[36m▶\033[0m %s\n' "$1" >&2; }
err()  { printf '\033[31m✗\033[0m %s\n' "$1" >&2; }
die()  { err "$1"; exit 1; }

# ── 도구 존재 확인 ───────────────────────────────────────────
for tool in git gh gemini; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool 이(가) 필요합니다. scripts/check-prereqs.sh 를 먼저 실행하세요."
done

# ── 레포/PR 컨텍스트 확인 ────────────────────────────────────
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "git 저장소 안에서 실행하세요."

# ── base 브랜치 결정 ─────────────────────────────────────────
base_branch="${1:-}"
if [[ -z "$base_branch" ]]; then
  base_branch="$(gh pr view --json baseRefName -q .baseRefName 2>/dev/null || true)"
fi
if [[ -z "$base_branch" ]]; then
  # origin/HEAD -> origin/<default> 에서 기본 브랜치 추출
  base_branch="$(git symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null | sed 's#^refs/remotes/origin/##' || true)"
fi
[[ -n "$base_branch" ]] || die "base 브랜치를 결정할 수 없습니다. 인자로 넘겨주세요: ./scripts/gemini-review.sh main"

log "base 브랜치: ${base_branch}"

# ── diff 계산 (merge-base 기준 three-dot) ────────────────────
base_ref="origin/${base_branch}"
git rev-parse --verify --quiet "$base_ref" >/dev/null || base_ref="$base_branch"
git rev-parse --verify --quiet "$base_ref" >/dev/null || die "base ref '${base_branch}' 를 찾을 수 없습니다. 'git fetch origin' 후 다시 시도하세요."

diff="$(git diff "${base_ref}...HEAD")"
[[ -n "$diff" ]] || die "리뷰할 변경사항이 없습니다 (${base_ref}...HEAD 가 비어 있음)."

diff_lines="$(printf '%s\n' "$diff" | wc -l | tr -d ' ')"
log "diff 수집 완료 (${diff_lines} 줄). gemini 리뷰 요청 중..."

# ── gemini 리뷰 ──────────────────────────────────────────────
# diff는 stdin으로, 리뷰 지침은 -p로 전달한다.
# 리뷰 기준(GEMINI.md)은 gemini CLI가 작업 디렉터리에서 자동으로 읽는다.
read -r -d '' prompt <<'PROMPT' || true
너는 숙련된 코드 리뷰어다. stdin으로 전달된 git diff를 리뷰하라.
리뷰 기준은 이 저장소의 GEMINI.md 를 따른다.

출력 형식(한국어, 마크다운):
## Gemini 코드 리뷰
- **요약**: 변경의 핵심을 1~2문장으로.
- **심각도별 지적사항**: 🔴 Critical / 🟠 High / 🟡 Medium / 🟢 Nit 으로 분류.
  각 항목은 `파일:라인` 형태로 위치를 명시하고, 문제와 권장 수정을 함께 제시.
- 지적할 것이 없으면 그 사실을 분명히 적는다.

diff에 없는 내용을 추측하지 말 것. 실제 변경된 라인에 근거해서만 말할 것.
PROMPT

review="$(printf '%s\n' "$diff" | gemini -p "$prompt" 2>/dev/null || true)"
[[ -n "$review" ]] || die "gemini 가 빈 응답을 반환했습니다. 인증 상태를 확인하세요 (scripts/check-prereqs.sh)."

comment_body="$(printf '%s\n\n---\n_로컬 gemini CLI 리뷰 · base=%s_\n' "$review" "$base_branch")"

# ── 게시 ─────────────────────────────────────────────────────
if [[ "${DRY_RUN:-0}" == "1" ]]; then
  log "DRY_RUN=1 — PR에 게시하지 않고 결과만 출력합니다."
  printf '%s\n' "$comment_body"
  exit 0
fi

log "PR 댓글 게시 중..."
printf '%s' "$comment_body" | gh pr comment --body-file - \
  || die "gh pr comment 실패. 현재 브랜치에 연결된 PR이 있는지 확인하세요 (gh pr view)."

log "완료 — gh pr view --comments 로 확인하세요."
