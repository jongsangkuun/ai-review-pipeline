# SETUP

`agent-ci-cd` 리뷰 파이프라인을 처음 돌리기 위한 설정 가이드.

## 1. 도구 설치

### gh (GitHub CLI)
```bash
brew install gh
gh auth login          # GitHub.com → HTTPS → 브라우저 인증
gh auth status         # 인증 확인
```

### gemini (Gemini CLI)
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

> 🔐 **시크릿은 절대 저장소에 커밋하지 않는다.** `GEMINI_API_KEY`는 환경변수로만 둔다.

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

## 3. 리뷰 한 사이클 돌려보기

```bash
# 작업 브랜치에서 변경을 커밋한 뒤
gh pr create --fill

# 게시 전 미리보기 (PR에 올리지 않음)
DRY_RUN=1 ./scripts/gemini-review.sh

# 실제 게시
./scripts/gemini-review.sh

# 결과 확인
gh pr view --comments
```

Claude Code에서는 `review-pipeline` 스킬이 2~6단계를 순서대로 진행한다.

## 4. (선택) 클라우드 리뷰 — GitHub Action

로컬 CLI 없이 PR에서 자동 리뷰를 받고 싶을 때 쓴다.

1. 저장소 시크릿 등록:
   ```bash
   gh secret set GEMINI_API_KEY
   ```
2. `.github/workflows/gemini-review.yml` 이 다음 시점에 동작한다:
   - PR이 열리거나 업데이트될 때
   - PR에 `@gemini-cli /review` 코멘트가 달릴 때
3. Action에 쓰인 업스트림 리뷰 액션의 **입력 스키마는 해당 액션 README로 확인**하고 버전 핀을 맞춘다.

> 로컬 방식과 클라우드 방식은 함께 켜도 되고, 하나만 써도 된다. 로컬이 기본이다.

## 트러블슈팅

| 증상 | 원인 / 조치 |
|------|-------------|
| `gemini 가 빈 응답` | 인증 미완료. `GEMINI_API_KEY` 또는 로그인 상태 확인. |
| `gh pr comment 실패` | 현재 브랜치에 연결된 PR이 없음. `gh pr view` 로 확인, 없으면 `gh pr create`. |
| `base ref 를 찾을 수 없음` | `git fetch origin` 후 재시도, 또는 인자로 base 지정: `./scripts/gemini-review.sh main`. |
| `리뷰할 변경사항이 없음` | base와 HEAD가 동일. 커밋했는지 확인. |
