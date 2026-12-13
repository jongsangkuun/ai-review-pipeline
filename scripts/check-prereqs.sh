#!/usr/bin/env bash
#
# check-prereqs.sh — gh·gemini·git 설치/인증 상태를 점검한다.
# 하나라도 미충족이면 비정상 종료(exit 1)하고 무엇을 고쳐야 하는지 알려준다.

set -euo pipefail

# ── 출력 헬퍼 ────────────────────────────────────────────────
ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$1"; }
info() { printf '  \033[36mℹ\033[0m %s\n' "$1"; }

fail_count=0
note() { bad "$1"; info "  → $2"; fail_count=$((fail_count + 1)); }

echo "사전조건 점검"
echo "─────────────"

# ── git ──────────────────────────────────────────────────────
if command -v git >/dev/null 2>&1; then
  ok "git 설치됨 ($(git --version | awk '{print $3}'))"
else
  note "git 미설치" "Xcode Command Line Tools 설치: xcode-select --install"
fi

# ── gh ───────────────────────────────────────────────────────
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

# ── gemini ───────────────────────────────────────────────────
if command -v gemini >/dev/null 2>&1; then
  ok "gemini 설치됨"
  # 비대화형 호출로 인증/응답 가능 여부를 가볍게 확인한다.
  if printf 'ping' | gemini -p 'reply with the single word: pong' >/dev/null 2>&1; then
    ok "gemini 인증/응답 확인됨"
  else
    note "gemini 응답 실패(미인증 가능성)" "gemini CLI 로그인 또는 GEMINI_API_KEY 설정 확인"
  fi
else
  note "gemini 미설치" "brew install gemini-cli (설치 후 인증 필요)"
fi

echo "─────────────"
if [[ "$fail_count" -eq 0 ]]; then
  ok "모든 사전조건 충족"
  exit 0
else
  bad "미충족 ${fail_count}건 — 위 안내대로 조치 후 다시 실행하세요."
  exit 1
fi
