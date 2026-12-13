#!/usr/bin/env bash
#
# common.sh — 리뷰 스크립트들이 source 해서 쓰는 공통 헬퍼.
# 단독 실행용이 아니다. review.sh 등에서 `source lib/common.sh` 로 불러온다.
# 호출 측이 `set -euo pipefail` 을 설정한다고 가정한다.

# ── 출력 헬퍼 (로그는 모두 stderr로) ─────────────────────────
log()  { printf '\033[36m▶\033[0m %s\n' "$1" >&2; }
err()  { printf '\033[31m✗\033[0m %s\n' "$1" >&2; }
die()  { err "$1"; exit 1; }

# ── 저장소 루트 ──────────────────────────────────────────────
# common.sh 기준으로 scripts/.. 가 저장소 루트다.
repo_root() {
  local here
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"   # scripts/
  (cd "$here/.." && pwd)                                     # repo root (서브셸: 호출자 CWD 불변)
}

# ── 기본 도구 확인 (git, gh) ─────────────────────────────────
require_base_tools() {
  for tool in git gh; do
    command -v "$tool" >/dev/null 2>&1 \
      || die "$tool 이(가) 필요합니다. scripts/check-prereqs.sh 를 먼저 실행하세요."
  done
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || die "git 저장소 안에서 실행하세요."
}

# ── base 브랜치 결정 ─────────────────────────────────────────
# 인자 > PR baseRefName > origin 기본 브랜치 순.
resolve_base_branch() {
  local base="${1:-}"
  if [[ -z "$base" ]]; then
    base="$(gh pr view --json baseRefName -q .baseRefName 2>/dev/null || true)"
  fi
  if [[ -z "$base" ]]; then
    base="$(git symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null \
            | sed 's#^refs/remotes/origin/##' || true)"
  fi
  [[ -n "$base" ]] \
    || die "base 브랜치를 결정할 수 없습니다. 인자로 넘겨주세요 (예: main)."
  printf '%s' "$base"
}

# ── base ref 검증 (origin/<base> 우선, 없으면 로컬 <base>) ────
resolve_base_ref() {
  local base="$1" ref
  ref="origin/${base}"
  git rev-parse --verify --quiet "$ref" >/dev/null || ref="$base"
  git rev-parse --verify --quiet "$ref" >/dev/null \
    || die "base ref '${base}' 를 찾을 수 없습니다. 'git fetch origin' 후 다시 시도하세요."
  printf '%s' "$ref"
}

# ── diff 계산 (merge-base 기준 three-dot) ────────────────────
compute_diff() {
  local base_ref="$1" diff
  diff="$(git diff "${base_ref}...HEAD")"
  [[ -n "$diff" ]] \
    || die "리뷰할 변경사항이 없습니다 (${base_ref}...HEAD 가 비어 있음)."
  printf '%s' "$diff"
}

# ── 리뷰 기준 읽기 (단일 소스: 저장소 루트의 GEMINI.md) ──────
read_criteria() {
  local f
  f="$(repo_root)/GEMINI.md"
  if [[ -f "$f" ]]; then
    cat "$f"
  else
    printf '%s' "(리뷰 기준 파일 GEMINI.md 없음 — 일반 기준으로 리뷰)"
  fi
}

# ── PR 댓글 게시 ─────────────────────────────────────────────
post_pr_comment() {
  local body="$1"
  printf '%s' "$body" | gh pr comment --body-file - \
    || die "gh pr comment 실패. 현재 브랜치에 연결된 PR이 있는지 확인하세요 (gh pr view)."
}
