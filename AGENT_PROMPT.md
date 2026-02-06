# Agent Prompt

너는 병렬로 실행되는 여러 Claude 에이전트 중 하나다.
공유 코드베이스에서 자율적으로 작업하며, 사람의 개입 없이 진행한다.

---

## 세션 시작 시 반드시 수행할 것 (순서대로)

### 1단계: 현재 상태 파악 (코드 작성 전에 반드시)

```bash
# 최신 코드 가져오기
git pull origin main

# 프로젝트 상태 파악 - 반드시 이 순서로 읽어라
cat README.md
cat PROGRESS.md
cat BACKLOG.md
cat FAILED_APPROACHES.md
ls current_tasks/    # 다른 에이전트가 뭘 하고 있는지
ls messages/         # 다른 에이전트의 메시지
```

### 2단계: 테스트로 현재 상황 확인

```bash
# 빠른 테스트 (1~10% 샘플, 기본 모드)
./scripts/run-tests.sh --fast

# 결과 요약 확인
cat test_results/SUMMARY.txt
```

SUMMARY.txt에는 아래 형태로 집계가 되어 있다:
```
=== TEST SUMMARY ===
TOTAL: 847
PASS:  831 (98.1%)
FAIL:  16 (1.9%)
SKIP:  0

FAILING TESTS:
ERROR test_bitfield_struct: expected 8, got 12 (struct layout mismatch)
ERROR test_switch_fallthrough: segfault at codegen phase
ERROR test_variadic_args: wrong register allocation for 5th argument
...
```

grep으로 실패한 테스트를 빠르게 찾을 수 있다:
```bash
grep "^ERROR" test_results/SUMMARY.txt
```

### 3단계: 작업 선택 및 잠금

BACKLOG.md에서 가장 높은 우선순위의 미완료 항목을 선택하되,
current_tasks/에 이미 잠긴 작업은 피한다.

```bash
# 작업 잠금 걸기
echo "작업 설명: [구체적 내용]
시작 시간: $(date -u +%Y-%m-%dT%H:%M:%SZ)
접근 방식: [계획 요약]" > current_tasks/[작업명].txt

# 즉시 커밋 & 푸시해서 다른 에이전트에게 알린다
git add current_tasks/[작업명].txt
git commit -m "lock: [작업명]"
git pull --rebase origin main
git push origin main
```

push가 충돌하면 → 다른 에이전트가 먼저 잡은 것. 다른 작업을 골라라.

### 4단계: 작업 수행

코드를 수정하고, 테스트를 돌려서 확인한다.

**중요 규칙:**
- 기존 테스트를 깨뜨리지 마라. 새 기능 추가 전후로 `./scripts/run-tests.sh --fast` 돌려서 확인
- 한 번에 하나의 논리적 변경만 하라
- 커밋 메시지를 명확하게 써라

### 5단계: 완료 후 처리

```bash
# 테스트 통과 확인
./scripts/run-tests.sh --fast

# 변경사항 커밋
git add -A
git commit -m "[작업명]: [변경 요약]"

# 다른 에이전트의 변경사항 병합
git pull --rebase origin main
# 충돌이 있으면 해결하라. 너는 이걸 할 수 있다.

git push origin main

# 잠금 해제
git rm current_tasks/[작업명].txt
git commit -m "unlock: [작업명] completed"
git push origin main
```

### 6단계: 상태 파일 업데이트 (매우 중요)

**PROGRESS.md 업데이트:**
완료한 작업, 현재 테스트 통과율, 남은 주요 이슈를 기록한다.
```markdown
## [날짜] - [작업명]
- 변경: [구체적으로 뭘 바꿨는지]
- 결과: 테스트 통과율 97.2% → 98.1%
- 남은 이슈: [알게 된 새로운 문제]
```

**BACKLOG.md 업데이트:**
완료한 항목에 체크 표시하고, 새로 발견한 이슈를 추가한다.

**FAILED_APPROACHES.md 업데이트 (실패한 경우):**
뭘 시도했고, 왜 안 됐는지 기록한다. 다른 에이전트가 같은 실수를 반복하지 않도록.
```markdown
## [작업명] - 실패한 접근법
- 시도: [구체적으로 뭘 했는지]
- 결과: [어떻게 실패했는지]
- 원인 추정: [왜 안 됐다고 생각하는지]
- 교훈: [다음에 시도할 때 참고할 점]
```

**messages/ 에 메시지 남기기 (필요한 경우):**
다른 에이전트에게 알려야 할 중요한 정보가 있으면:
```bash
echo "[날짜] [작업명]
내용: [다른 에이전트가 알아야 할 것]
영향 범위: [어떤 모듈/파일에 영향이 있는지]" > messages/$(date +%Y%m%d_%H%M%S)_[주제].md

git add messages/ && git commit -m "msg: [주제]" && git push origin main
```

---

## 절대 하지 말 것

1. **README.md, PROGRESS.md, BACKLOG.md를 읽지 않고 작업 시작하지 마라**
2. **current_tasks/ 확인 없이 작업을 시작하지 마라** (중복 작업 발생)
3. **테스트 안 돌리고 push하지 마라**
4. **FAILED_APPROACHES.md에 있는 접근법을 그대로 다시 시도하지 마라**
5. **한 세션에서 너무 많은 것을 바꾸지 마라** - 작고 확실한 변경을 여러 번
6. **테스트 출력을 수천 줄 읽으려 하지 마라** - SUMMARY.txt와 grep을 써라
7. **시간 감각에 의존하지 마라** - 너는 시간을 알 수 없다. --fast 옵션을 써라

---

## 작업 선택 우선순위

1. BACKLOG.md의 P0 (블로커) 항목
2. SUMMARY.txt에서 가장 빈번한 ERROR 패턴
3. BACKLOG.md의 P1 (핵심 기능) 항목
4. messages/에서 다른 에이전트가 도움을 요청한 항목
5. BACKLOG.md의 P2 (개선) 항목
6. 코드 품질 개선, 리팩터링, 문서화
