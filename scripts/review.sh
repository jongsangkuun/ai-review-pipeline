#!/usr/bin/env bash
#
# review.sh — 선택한 리뷰어(gemini / codex / 둘 다)로 현재 PR의 diff를 리뷰하고
#             각 리뷰어의 결과를 PR에 "별도 댓글"로 게시한다.
#
# 사용법:
#   REVIEWERS="gemini codex" ./scripts/review.sh [BASE_BRANCH]
#   REVIEWERS=gemini          ./scripts/review.sh
#   REVIEWERS=codex           ./scripts/review.sh
#   ./scripts/review.sh                       # REVIEWERS 미설정 시 기본값 gemini
#
# 환경변수:
#   REVIEWERS   공백/쉼표로 구분한 리뷰어 목록 {gemini, codex}. 기본 "gemini".
#   DRY_RUN=1   PR에 게시하지 않고 결과를 표준출력으로만 보여준다.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "${script_dir}/lib/common.sh"

# ── 리뷰어 목록 파싱/검증 ────────────────────────────────────
# 공백/쉼표 구분 문자열을 검증·중복제거해 공백으로 이어 출력한다.
# (macOS 기본 bash 3.2 호환을 위해 mapfile/readarray 미사용)
parse_reviewers() {
  local raw="${REVIEWERS:-gemini}" r out=""
  for r in ${raw//,/ }; do
    case "$r" in
      gemini|codex)
        [[ " $out " == *" $r "* ]] || out="${out:+$out }$r" ;;
      *) die "알 수 없는 리뷰어: '$r' (허용: gemini, codex)" ;;
    esac
  done
  [[ -n "$out" ]] || die "REVIEWERS 가 비어 있습니다."
  printf '%s' "$out"
}

# ── 공통 리뷰 프롬프트 (기준 주입) ───────────────────────────
build_prompt() {
  local criteria="$1"
  cat <<PROMPT
너는 숙련된 코드 리뷰어다. stdin으로 전달된 git diff를 아래 "리뷰 기준"에 따라 리뷰하라.
실제 변경된 라인에만 근거하고, diff에 없는 내용은 추측하지 마라.

출력 형식(한국어, 마크다운):
- 요약: 변경의 핵심을 1~2문장으로.
- 심각도별 지적: 🔴 Critical / 🟠 High / 🟡 Medium / 🟢 Nit. 각 항목은 \`파일:라인\` 과 함께.
- 지적할 것이 없으면 "지적사항 없음"이라고 분명히 적어라.

===== 리뷰 기준 =====
${criteria}
PROMPT
}

# 리뷰어 CLI 1회 호출 시간 제한(초). 과부하 시 CLI 재시도 백오프가 길어질 수 있어 상한을 둔다.
REVIEW_TIMEOUT="${REVIEW_TIMEOUT:-300}"

# ── 리뷰어 CLI 공통 실행 ─────────────────────────────────────
# stdin=diff, stdout=리뷰 마크다운. stderr는 보존해 실패 시 원인을 노출한다
# (이전엔 2>/dev/null 로 삼켜서 503 과부하 등 실패 원인이 보이지 않았음).
# 호출은 REVIEW_TIMEOUT 로 상한을 둔다. 반환 stdout 은 성공했을 때만 채워진다.
run_cli() {
  local name="$1" diff="$2"; shift 2   # 나머지 $@ = 실행할 CLI와 인자
  local errf out rc=0
  local -a to_cmd=()                    # 타임아웃 프리픽스(있으면). 단어분리 없이 배열로 호출.
  if   command -v timeout  >/dev/null 2>&1; then to_cmd=(timeout  "$REVIEW_TIMEOUT")
  elif command -v gtimeout >/dev/null 2>&1; then to_cmd=(gtimeout "$REVIEW_TIMEOUT")
  fi
  errf="$(mktemp)"
  if out="$(printf '%s\n' "$diff" | ${to_cmd[@]+"${to_cmd[@]}"} "$@" 2>"$errf")"; then rc=0; else rc=$?; fi

  if [[ $rc -ne 0 || -z "$out" ]]; then
    [[ $rc -eq 124 ]] && err "[$name] ${REVIEW_TIMEOUT}초 타임아웃 — 과부하 가능. 잠시 후 다시 실행하세요."
    if grep -qiE '503|high demand|unavailable|overload|rate.?limit|429|quota' "$errf" 2>/dev/null; then
      err "[$name] 서비스 과부하/쿼터(503/429) 감지 — 잠시 후 다시 실행하세요."
    fi
    local tail_err; tail_err="$(tail -n 3 "$errf" 2>/dev/null || true)"
    [[ -n "$tail_err" ]] && err "[$name] stderr(마지막 3줄): ${tail_err}"
  fi
  rm -f "$errf"
  printf '%s' "$out"
}

# ── 리뷰어별 실행기 (stdin=diff, stdout=리뷰 마크다운) ───────
run_gemini() {
  local prompt="$1" diff="$2"
  command -v gemini >/dev/null 2>&1 || die "gemini 미설치. scripts/check-prereqs.sh 참고."
  run_cli gemini "$diff" gemini -p "$prompt"
}

run_codex() {
  local prompt="$1" diff="$2"
  command -v codex >/dev/null 2>&1 || die "codex 미설치. scripts/check-prereqs.sh 참고."
  # codex exec: 프롬프트=지시, 파이프된 stdin=추가 컨텍스트, 최종 결과만 stdout.
  run_cli codex "$diff" codex exec --ephemeral "$prompt"
}

# ── 메인 ─────────────────────────────────────────────────────
main() {
  require_base_tools

  local base_branch base_ref diff criteria prompt
  base_branch="$(resolve_base_branch "${1:-}")"
  log "base 브랜치: ${base_branch}"
  base_ref="$(resolve_base_ref "$base_branch")"
  diff="$(compute_diff "$base_ref")"
  log "diff 수집 완료 ($(printf '%s\n' "$diff" | wc -l | tr -d ' ') 줄)"

  criteria="$(read_criteria)"
  prompt="$(build_prompt "$criteria")"

  local reviewers
  reviewers="$(parse_reviewers)"   # 잘못된 값이면 die → set -e 로 중단
  log "리뷰어: ${reviewers}"

  local failures=0 reviewer label review body
  for reviewer in $reviewers; do
    log "[$reviewer] 리뷰 요청 중..."
    case "$reviewer" in
      gemini) label="Gemini"; review="$(run_gemini "$prompt" "$diff")" ;;
      codex)  label="Codex";  review="$(run_codex  "$prompt" "$diff")" ;;
    esac

    if [[ -z "$review" ]]; then
      err "[$reviewer] 빈 응답 — 위 stderr/과부하 안내 또는 scripts/check-prereqs.sh 를 확인하세요. 건너뜀."
      failures=$((failures + 1))
      continue
    fi

    body="$(printf '## %s 코드 리뷰\n\n%s\n\n---\n_%s · base=%s_\n' \
            "$label" "$review" "$reviewer CLI 리뷰" "$base_branch")"

    if [[ "${DRY_RUN:-0}" == "1" ]]; then
      log "[$reviewer] DRY_RUN=1 — 게시하지 않고 출력합니다."
      printf '%s\n\n' "$body"
    else
      log "[$reviewer] PR 댓글 게시 중..."
      post_pr_comment "$body"
    fi
  done

  if [[ "$failures" -gt 0 ]]; then
    die "${failures}개 리뷰어가 실패했습니다. 위 메시지를 확인하세요."
  fi
  log "완료 — gh pr view --comments 로 확인하세요."
}

main "$@"
