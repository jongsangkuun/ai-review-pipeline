# agent-ci-cd

> 작업 완료 → **셀프 리뷰 → PR → Gemini 리뷰 → 댓글 반영**을 한 사이클로 자동화하는 워크플로우 템플릿.

코드 작업이 끝나면 사람이 머지하기 전에 **두 단계 리뷰 게이트**(셀프 + Gemini)를 통과시킨다. 리뷰는 로컬 `gemini` CLI가 PR diff를 읽고, 그 결과를 `gh`로 PR 댓글에 올린다. Claude Code 스킬 하나로 전 과정을 순서대로 실행한다.

## 워크플로우

```
1. 작업 완료
2. 셀프 리뷰        (Claude 직접 / /code-review)
3. PR 생성          (gh pr create)
4. Gemini 리뷰      (git diff → gemini CLI → gh pr comment)
5. 리뷰 댓글 확인    (gh pr view --comments)
6. 지적사항 반영 수정 (1 사이클)
```

## 빠른 시작

```bash
# 0) 사전조건 점검 (gh, gemini, git)
./scripts/check-prereqs.sh

# 1) 작업 브랜치에서 PR 생성 후
gh pr create --fill

# 2) 로컬 Gemini 리뷰를 PR에 게시
./scripts/gemini-review.sh

# 3) 리뷰 댓글 확인
gh pr view --comments
```

Claude Code에서는 `review-pipeline` 스킬이 2~6단계를 순서대로 진행한다.

## 사전조건

| 도구 | 용도 | 설치 |
|------|------|------|
| [`gh`](https://cli.github.com) | PR 생성·댓글 읽기/쓰기 | `brew install gh && gh auth login` |
| [`gemini`](https://github.com/google-gemini/gemini-cli) | diff 리뷰(비대화형 `-p`) | `brew install gemini-cli` + 인증 |
| `git` | diff 계산 | 기본 포함 |

자세한 설정은 [`docs/SETUP.md`](docs/SETUP.md) 참고.

## 구성

| 경로 | 설명 |
|------|------|
| `scripts/gemini-review.sh` | PR diff를 `gemini`로 리뷰해 `gh`로 PR에 댓글 |
| `scripts/check-prereqs.sh` | `gh`·`gemini`·`git` 설치/인증 점검 |
| `.claude/skills/review-pipeline/SKILL.md` | Claude Code 리뷰 파이프라인 스킬 |
| `GEMINI.md` | 로컬 gemini가 자동으로 읽는 리뷰 기준 |
| `.github/workflows/gemini-review.yml` | (선택) 클라우드에서 PR 리뷰하는 GitHub Action |

## 두 가지 리뷰 방식

- **로컬 (기본):** `scripts/gemini-review.sh` — 내 머신의 `gemini` CLI가 리뷰, `gh`로 게시. 클라우드 시크릿 불필요.
- **클라우드 (선택):** `.github/workflows/gemini-review.yml` — PR open 또는 `@gemini-cli /review` 코멘트 시 GitHub Actions에서 리뷰. repo 시크릿 `GEMINI_API_KEY` 필요. 입력 스키마는 업스트림 액션 README로 확인할 것.

## 라이선스

[Apache License 2.0](LICENSE) — 누구나 자유롭게 사용·수정·배포할 수 있다.
