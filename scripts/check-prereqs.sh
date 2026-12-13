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
# ping 호출은 타임아웃으로 상한을 둔다(과부하 시 CLI 재시도 백오프로 무한 대기 방지).
PING_TIMEOUT="${PING_TIMEOUT:-60}"
to_cmd=()   # 타임아웃 프리픽스(있으면). 단어분리 없이 배열로 호출한다.
if   command -v timeout  >/dev/null 2>&1; then to_cmd=(timeout  "$PING_TIMEOUT")
elif command -v gtimeout >/dev/null 2>&1; then to_cmd=(gtimeout "$PING_TIMEOUT")
fi

reviewers_available=0

# check_reviewer <bin> <install_hint> <ping-cmd...>
# 인증/응답이 확인(rc=0)되거나 과부하로 확인 보류(rc=124=타임아웃)면 "사용 가능"으로 집계한다.
# 명백한 인증 실패(그 외 rc)는 집계에서 제외해, 인증된 리뷰어가 하나도 없으면 실패하도록 한다.
check_reviewer() {
  local bin="$1" hint="$2"; shift 2
  if ! command -v "$bin" >/dev/null 2>&1; then
    warn "$bin 미설치 (선택) — $hint"
    return
  fi
  ok "$bin 설치됨"
  local rc=0
  printf 'ping' | ${to_cmd[@]+"${to_cmd[@]}"} "$@" >/dev/null 2>&1 || rc=$?
  if [[ $rc -eq 0 ]]; then
    ok "$bin 인증/응답 확인됨"
    reviewers_available=$((reviewers_available + 1))
  elif [[ $rc -eq 124 ]]; then
    warn "$bin 응답 지연(${PING_TIMEOUT}s 초과, 과부하 가능) — 인증 확인 보류, 사용 가능으로 집계"
    reviewers_available=$((reviewers_available + 1))
  else
    warn "$bin 응답 실패(미인증 가능성) — 로그인/API 키 확인 (사용 가능 집계 제외)"
  fi
}

echo "─ 리뷰어 (최소 1개 필요) ─"
check_reviewer gemini "brew install gemini-cli" \
  gemini -p 'reply with the single word: pong'
check_reviewer codex  "https://developers.openai.com/codex 참고" \
  codex exec --ephemeral 'reply with the single word: pong'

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
