# SETUP

`agent-ci-cd` 리뷰 파이프라인을 처음 돌리기 위한 설정 가이드.

## 1. 도구 설치

### gh (GitHub CLI)
```bash
brew install gh
gh auth login          # GitHub.com → HTTPS → 브라우저 인증
gh auth status         # 인증 확인
```

### 리뷰어 CLI (gemini / codex 중 최소 1개)

사용하려는 조합에 포함된 것만 설치·인증하면 된다.

#### gemini (Gemini CLI)
```bash
brew install gemini-cli
```
설치 후 인증이 필요하다. 둘 중 하나:

- **API 키 방식**
  ```bash
  export GEMINI_API_KEY="..."   # ~/.zshrc 등에 추가
  ```
  키는 [Google AI Studio](https://aistudio.google.com/apikey)에서 발급한다.
- **로그인 방식**: `gemini` 를 한 번 실행해 대화형 로그인 절차를 따른다.

#### codex (OpenAI Codex CLI)
[OpenAI Codex CLI](https://developers.openai.com/codex)를 설치한 뒤 인증한다.

- `codex` 를 한 번 실행해 대화형 로그인(ChatGPT 계정)으로 인증하거나,
- API 키 방식이면 `OPENAI_API_KEY` 를 환경변수로 설정한다.

비대화형 리뷰는 `codex exec --ephemeral "<지시>"` 형태로 호출된다(세션파일 미저장).

> 🔐 **시크릿은 절대 저장소에 커밋하지 않는다.** `GEMINI_API_KEY`·`OPENAI_API_KEY`는 환경변수로만 둔다.

### git
macOS는 Xcode Command Line Tools에 포함된다.
```bash
xcode-select --install   # 필요 시
```

## 2. 사전조건 점검

```bash
./scripts/check-prereqs.sh
```
`✓` 가 모두 뜨면 준비 완료. `✗` 가 있으면 안내 메시지대로 조치한다.

## 3. 리뷰어 선택

`REVIEWERS` 환경변수로 누가 리뷰할지 고른다(공백 또는 쉼표 구분, 기본값 `gemini`).

| 조합 | 명령 |
|------|------|
| 둘 다 | `REVIEWERS="gemini codex" ./scripts/review.sh` |
| gemini만 | `REVIEWERS=gemini ./scripts/review.sh` 또는 `./scripts/gemini-review.sh` |
| codex만 | `REVIEWERS=codex ./scripts/review.sh` 또는 `./scripts/codex-review.sh` |

선택한 리뷰어마다 **별도 PR 댓글**로 결과가 올라간다.

## 4. 리뷰 한 사이클 돌려보기

```bash
# 작업 브랜치에서 변경을 커밋한 뒤
gh pr create --fill

# 게시 전 미리보기 (PR에 올리지 않음)
DRY_RUN=1 REVIEWERS="gemini codex" ./scripts/review.sh

# 실제 게시
REVIEWERS="gemini codex" ./scripts/review.sh

# 결과 확인
gh pr view --comments
```

Claude Code에서는 `review-pipeline` 스킬이 2~6단계를 순서대로 진행한다.

## 5. (선택) 클라우드 리뷰 — GitHub Action

로컬 CLI 없이 PR에서 자동 리뷰를 받고 싶을 때 쓴다. gemini·codex 각각의 워크플로가 있다.

1. 저장소 시크릿 등록(쓰는 쪽만):
   ```bash
   gh secret set GEMINI_API_KEY    # gemini-review.yml 용
   gh secret set OPENAI_API_KEY    # codex-review.yml 용
   ```
2. 워크플로 동작 시점:
   - `gemini-review.yml`: PR open/update, 또는 PR에 `@gemini-cli /review` 코멘트.
   - `codex-review.yml`: PR open/update, 또는 PR에 `@codex /review` 코멘트.
3. 두 Action 모두 업스트림 리뷰 액션의 **입력 스키마를 해당 액션 README로 확인**하고 버전 핀(릴리스 태그/커밋 SHA)을 맞춘다. (파일 상단 주석에 안내)

> 로컬 방식과 클라우드 방식은 함께 켜도 되고, 하나만 써도 된다. 로컬이 기본이다.

## 트러블슈팅

| 증상 | 원인 / 조치 |
|------|-------------|
| `gemini/codex 빈 응답` | 해당 CLI 인증 미완료. `GEMINI_API_KEY`/`OPENAI_API_KEY` 또는 로그인 상태 확인. |
| `알 수 없는 리뷰어` | `REVIEWERS` 값은 `gemini`·`codex` 만 허용. 오타 확인. |
| `gh pr comment 실패` | 현재 브랜치에 연결된 PR이 없음. `gh pr view` 로 확인, 없으면 `gh pr create`. |
| `base ref 를 찾을 수 없음` | `git fetch origin` 후 재시도, 또는 인자로 base 지정: `./scripts/gemini-review.sh main`. |
| `리뷰할 변경사항이 없음` | base와 HEAD가 동일. 커밋했는지 확인. |
