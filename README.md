# agent-ci-cd

> 작업 완료 → **셀프 리뷰 → PR → AI 리뷰(Gemini·Codex) → 댓글 반영**을 한 사이클로 자동화하는 워크플로우 템플릿.

코딩은 Claude가 하고, 사람이 머지하기 전에 **두 단계 리뷰 게이트**(셀프 + AI 리뷰)를 통과시킨다. AI 리뷰는 **gemini·codex 중 선택한 리뷰어**(둘 다 / 하나만)가 PR diff를 읽고, 그 결과를 각자 `gh`로 PR 댓글에 올린다. 리뷰 기준은 모든 리뷰어가 동일하게 공유한다. Claude Code 스킬 하나로 전 과정을 순서대로 실행한다.

## 리뷰어 조합

| 조합 | 실행 |
|------|------|
| gemini + codex | `REVIEWERS="gemini codex" ./scripts/review.sh` |
| gemini만 | `REVIEWERS=gemini ./scripts/review.sh` · 또는 `./scripts/gemini-review.sh` |
| codex만 | `REVIEWERS=codex ./scripts/review.sh` · 또는 `./scripts/codex-review.sh` |

`REVIEWERS` 미설정 시 기본값은 `gemini`. 선택한 리뷰어마다 **별도 PR 댓글**로 결과가 올라간다.

## 워크플로우

```
1. 작업 완료 (Claude 코딩)
2. 셀프 리뷰        (Claude 직접 / /code-review)
3. PR 생성          (gh pr create)
4. AI 리뷰          (git diff → gemini/codex → gh pr comment, 리뷰어별 댓글)
5. 리뷰 댓글 확인    (gh pr view --comments)
6. 지적사항 반영 수정 (1 사이클)
```

## 빠른 시작

```bash
# 0) 사전조건 점검 (git, gh, 그리고 gemini/codex 중 최소 1개)
./scripts/check-prereqs.sh

# 1) 작업 브랜치에서 PR 생성 후
gh pr create --fill

# 2) 선택한 리뷰어로 PR 리뷰 게시 (예: 둘 다)
REVIEWERS="gemini codex" ./scripts/review.sh
#   게시 없이 미리보기: DRY_RUN=1 REVIEWERS="gemini codex" ./scripts/review.sh

# 3) 리뷰 댓글 확인
gh pr view --comments
```

Claude Code에서는 `review-pipeline` 스킬이 2~6단계를 순서대로 진행한다.

## 사전조건

| 도구 | 용도 | 설치 | 필수 |
|------|------|------|------|
| `git` | diff 계산 | 기본 포함 | ✅ |
| [`gh`](https://cli.github.com) | PR 생성·댓글 읽기/쓰기 | `brew install gh && gh auth login` | ✅ |
| [`gemini`](https://github.com/google-gemini/gemini-cli) | diff 리뷰(비대화형 `-p`) | `brew install gemini-cli` + 인증 | 리뷰어 중 택1 |
| [`codex`](https://developers.openai.com/codex) | diff 리뷰(비대화형 `codex exec`) | OpenAI Codex CLI 설치 + 인증 | 리뷰어 중 택1 |

gemini·codex는 **사용하려는 조합에 포함된 것만** 설치·인증되어 있으면 된다(최소 1개).
자세한 설정은 [`docs/SETUP.md`](docs/SETUP.md) 참고.

## 구성

| 경로 | 설명 |
|------|------|
| `scripts/review.sh` | 메인 진입점. `REVIEWERS` 로 선택한 리뷰어들을 돌려 PR에 리뷰어별 댓글 게시 |
| `scripts/gemini-review.sh` | `REVIEWERS=gemini` 고정 래퍼(하위호환) |
| `scripts/codex-review.sh` | `REVIEWERS=codex` 고정 래퍼 |
| `scripts/lib/common.sh` | base/diff 계산·댓글 게시 등 공통 헬퍼 |
| `scripts/check-prereqs.sh` | git·gh + 리뷰어 CLI(gemini/codex) 설치/인증 점검 |
| `.claude/skills/review-pipeline/SKILL.md` | Claude Code 리뷰 파이프라인 스킬 |
| `GEMINI.md` | 모든 리뷰어가 공유하는 리뷰 기준(단일 소스) |
| `AGENTS.md` | codex 관례 지침 — `GEMINI.md` 기준을 가리킴 |
| `.github/workflows/gemini-review.yml` | (선택) 클라우드 Gemini 리뷰 Action |
| `.github/workflows/codex-review.yml` | (선택) 클라우드 Codex 리뷰 Action(스켈레톤) |

## 두 가지 리뷰 방식

- **로컬 (기본):** `scripts/review.sh` — 내 머신의 `gemini`/`codex` CLI가 리뷰, `gh`로 게시. 클라우드 시크릿 불필요.
- **클라우드 (선택):** GitHub Actions에서 PR 리뷰.
  - `gemini-review.yml`: PR open 또는 `@gemini-cli /review` 코멘트 시. repo 시크릿 `GEMINI_API_KEY`.
  - `codex-review.yml`: PR open 또는 `@codex /review` 코멘트 시. repo 시크릿 `OPENAI_API_KEY`.
  - 두 Action 모두 **업스트림 액션 버전 핀/입력 스키마를 README로 확인**할 것(파일 상단 주석 참고).

## 라이선스

[Apache License 2.0](LICENSE) — 누구나 자유롭게 사용·수정·배포할 수 있다.
