#!/usr/bin/env bash
#
# gemini-review.sh — gemini 단독 리뷰 래퍼 (하위호환).
# 실제 동작은 review.sh 가 담당한다. REVIEWERS=gemini 로 고정 호출한다.
#
# 사용법:  ./scripts/gemini-review.sh [BASE_BRANCH]
# 환경변수: DRY_RUN=1 (게시 없이 출력)

set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REVIEWERS=gemini exec "${script_dir}/review.sh" "$@"
