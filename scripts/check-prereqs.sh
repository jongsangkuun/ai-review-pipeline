#!/usr/bin/env bash
#
# check-prereqs.sh — 리뷰 파이프라인 사전조건을 점검한다.
#   필수: git, gh(인증), 리뷰어 CLI 최소 1개(gemini 또는 codex, 인증 포함).
#   미충족이면 비정상 종료(exit 1)하고 무엇을 고쳐야 하는지 알려준다.

set -euo pipefail

# ── 출력 헬퍼 ────────────────────────────────────────────────
ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$1"; }
info() { printf '    \033[36mℹ\033[0m %s\n' "$1"; }

fail_count=0
note() { bad "$1"; info "→ $2"; fail_count=$((fail_count + 1)); }

echo "사전조건 점검"
echo "─────────────"

# ── git (필수) ───────────────────────────────────────────────
if command -v git >/dev/null 2>&1; then
  ok "git 설치됨 ($(git --version | awk '{print $3}'))"
else
  note "git 미설치" "Xcode Command Line Tools 설치: xcode-select --install"
fi

# ── gh (필수) ────────────────────────────────────────────────
if command -v gh >/dev/null 2>&1; then
  ok "gh 설치됨 ($(gh --version | head -n1 | awk '{print $3}'))"
  if gh auth status >/dev/null 2>&1; then
    ok "gh 인증됨"
  else
    note "gh 미인증" "gh auth login"
  fi
else
  note "gh 미설치" "brew install gh && gh auth login"
fi

# ── 리뷰어 CLI (최소 1개 필수) ───────────────────────────────
echo "─ 리뷰어 (최소 1개 필요) ─"
reviewers_available=0

# gemini
if command -v gemini >/dev/null 2>&1; then
  ok "gemini 설치됨"
  if printf 'ping' | gemini -p 'reply with the single word: pong' >/dev/null 2>&1; then
    ok "gemini 인증/응답 확인됨"
    reviewers_available=$((reviewers_available + 1))
  else
    warn "gemini 응답 실패(미인증 가능성) — gemini 로그인 또는 GEMINI_API_KEY 확인"
  fi
else
  warn "gemini 미설치 (선택) — brew install gemini-cli"
fi

# codex
if command -v codex >/dev/null 2>&1; then
  ok "codex 설치됨"
  if printf 'ping' | codex exec --ephemeral 'reply with the single word: pong' >/dev/null 2>&1; then
    ok "codex 인증/응답 확인됨"
    reviewers_available=$((reviewers_available + 1))
  else
    warn "codex 응답 실패(미인증 가능성) — codex 로그인 확인"
  fi
else
  warn "codex 미설치 (선택) — https://developers.openai.com/codex 참고"
fi

if [[ "$reviewers_available" -eq 0 ]]; then
  note "사용 가능한 리뷰어 CLI 없음" "gemini 또는 codex 중 최소 1개를 설치·인증하세요."
fi

echo "─────────────"
if [[ "$fail_count" -eq 0 ]]; then
  ok "모든 사전조건 충족 (사용 가능한 리뷰어: ${reviewers_available}개)"
  exit 0
else
  bad "미충족 ${fail_count}건 — 위 안내대로 조치 후 다시 실행하세요."
  exit 1
fi
