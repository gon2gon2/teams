# Backlog

우선순위별 작업 목록. 에이전트는 위에서부터 미완료 항목을 선택한다.
완료 시 [x]로 표시하고 완료 날짜를 기입한다.

---

## P0 - 블로커 (즉시 해결 필요)

### 메시지 시스템 기반 구축

- [ ] **메시지 프로토콜 정의** — `messages/` 디렉토리의 메시지 형식을 표준화한다. 파일명: `{timestamp}_{seq}_{sender}_{topic}.md`, 본문: YAML frontmatter(from, to, type, priority) + 마크다운 본문. 메시지 타입: `request`, `response`, `broadcast`, `escalation`
- [ ] **메시지 라우터 스크립트 작성** — `scripts/message-router.sh` 구현. 에이전트가 자기에게 온 메시지를 필터링(`to` 필드로), 읽은 메시지를 `messages/archive/`로 이동, 미읽은 메시지 수 리포트

### 오케스트레이터 기반 구축

- [ ] **assignments/ 디렉토리 구조 설계** — 각 에이전트의 할당 파일 형식 정의: `assignments/{agent_id}.md`. 내용: 현재 작업, 우선순위, 의존성, 완료 기준. 오케스트레이터만 이 디렉토리를 수정한다
- [ ] **ORCHESTRATOR_PROMPT.md 작성** — 오케스트레이터 에이전트 전용 프롬프트. 코드를 직접 작성하지 않고, PROGRESS.md/테스트 결과/커밋 로그를 읽어 상황을 판단하고, assignments/에 작업을 분배하고, 중복 작업을 감지하여 조정하고, BACKLOG.md를 업데이트한다

---

## P1 - 핵심 기능

### 에이전트 간 통신

- [ ] **AGENT_PROMPT.md에 메시지 읽기/쓰기 규칙 추가** — 세션 시작 시 `messages/`에서 자기에게 온 메시지를 확인, 작업 완료 시 영향받는 에이전트에게 메시지 발송, `escalation` 타입 메시지는 즉시 처리하는 규칙 추가
- [ ] **에이전트 간 의존성 알림 구현** — 에이전트가 다른 에이전트의 작업 결과에 의존할 때 `type: request` 메시지를 보내고, 수신 에이전트는 완료 후 `type: response`로 응답하는 흐름 구현. `scripts/check-dependencies.sh`로 대기 중인 의존성 확인
- [ ] **메시지 TTL 및 정리 정책** — 24시간 이상 된 메시지를 자동으로 `messages/archive/`로 이동하는 `scripts/cleanup-messages.sh` 구현. entrypoint에서 세션 시작마다 실행

### 오케스트레이터 에이전트

- [ ] **docker-compose.yml에 오케스트레이터 서비스 추가** — `AGENT_ROLE=orchestrator`, 다른 워커 에이전트보다 긴 세션 간격(30초), 별도 로그 디렉토리 `agent_logs/orchestrator/`
- [ ] **agent-entrypoint.sh에 오케스트레이터 모드 분기 추가** — `AGENT_ROLE=orchestrator`일 때 다른 실행 흐름: 코드 작성 대신 상태 분석 → 작업 분배 → BACKLOG 업데이트 사이클
- [ ] **오케스트레이터의 상태 분석 로직 설계** — PROGRESS.md 파싱, `git log --oneline -20`으로 최근 활동 파악, `current_tasks/` 스캔으로 진행 중 작업 파악, `test_results/SUMMARY.txt`로 품질 상태 확인. 이를 종합해 `STATUS_REPORT.md` 자동 생성
- [ ] **오케스트레이터의 작업 분배 알고리즘** — 에이전트 역할(general/test/quality/docs)에 맞는 작업 매칭, 현재 진행 중 작업과의 충돌 방지, 에이전트별 최근 성공/실패 이력 기반 할당 우선순위 조정
- [ ] **AGENT_PROMPT.md에 assignments 확인 규칙 추가** — 세션 시작 시 `assignments/{자기_AGENT_ID}.md`가 있으면 BACKLOG.md보다 우선 처리, 완료 시 assignments 파일에 결과 기록, 불가능한 작업이면 `escalation` 메시지로 오케스트레이터에 알림

### 고수준 목표 관리

- [ ] **GOALS.md 도입** — BACKLOG.md 위의 상위 레벨 목표 파일. 마일스톤 단위(예: "v0.1 — 기본 통신 시스템", "v0.2 — 오케스트레이터 운영"), 각 마일스톤별 완료 기준과 진행률(%), 오케스트레이터가 자동 업데이트
- [ ] **BACKLOG↔GOALS 연결** — BACKLOG 항목에 `[GOAL:v0.1]` 태그 추가, 오케스트레이터가 BACKLOG 완료 상태를 기반으로 GOALS.md 진행률 자동 계산
- [ ] **ARCHITECTURE_DECISIONS.md 관리 프로세스** — 오케스트레이터가 아키텍처 결정이 필요한 시점을 감지(예: 같은 문제로 2번 이상 실패), ADR 형식으로 결정 기록(컨텍스트, 결정, 결과), 에이전트는 세션 시작 시 최근 ADR을 확인

---

## P2 - 개선

### 웹 대시보드

- [ ] **대시보드 백엔드 API 서버** — `src/dashboard/` 디렉토리에 경량 웹서버(Node.js/Express 또는 Python/FastAPI). git 리포지토리를 읽어서 REST API 제공: `GET /api/status` (PROGRESS.md 파싱), `GET /api/backlog` (BACKLOG.md 파싱), `GET /api/agents` (current_tasks/ + 최근 로그), `GET /api/messages` (messages/ 목록)
- [ ] **실시간 로그 스트리밍** — `GET /api/logs/:agent_id/stream` (SSE). `agent_logs/` 디렉토리를 watch하여 새로운 로그를 실시간 전송. docker-compose에서 로그 볼륨 마운트 추가
- [ ] **대시보드 프론트엔드** — React 또는 간단한 HTML+JS SPA. 메인 화면: 에이전트 상태 카드(6개), 현재 작업, 마지막 활동 시간. BACKLOG 뷰: 드래그 앤 드롭으로 우선순위 변경 가능. 타임라인 뷰: git 커밋 히스토리를 시각화. 메시지 뷰: 에이전트 간 메시지 흐름 시각화
- [ ] **대시보드 Docker 서비스 추가** — docker-compose.yml에 `dashboard` 서비스 추가. 포트 3000 노출, upstream.git 볼륨 마운트, agent_logs 볼륨 마운트

### 관찰가능성 (Observability)

- [ ] **에이전트 활동 메트릭 수집** — 세션당 소요 시간, 성공/실패 횟수, 커밋 수, 테스트 통과율 변화. `agent_logs/`에서 파싱하여 `metrics/` 디렉토리에 JSON으로 저장
- [ ] **이상 탐지 알림** — 에이전트가 3세션 연속 실패하면 오케스트레이터에 `escalation` 메시지, 테스트 통과율이 5% 이상 하락하면 P0 블로커 자동 생성, 30분 이상 커밋 없는 에이전트 감지
- [ ] **일간 리포트 자동 생성** — `scripts/daily-report.sh`가 하루 동안의 활동을 요약: 완료 작업 수, 테스트 통과율 변화 그래프(ASCII), 에이전트별 기여도, 새로 발견된 이슈

### 에이전트 협업 개선

- [ ] **코드 리뷰 워크플로우** — 에이전트가 push 전에 `reviews/` 디렉토리에 diff를 올리고, quality 에이전트가 리뷰 후 승인/반려. 반려 시 피드백 메시지와 함께 원래 에이전트에게 반환
- [ ] **에이전트 전문성 프로파일** — `agent_profiles/{agent_id}.md`에 각 에이전트의 성공/실패 이력 기반 전문성 기록. 오케스트레이터가 작업 할당 시 참고. 예: "worker_1은 codegen 작업 성공률 90%, parser 작업 성공률 40%"
- [ ] **페어 작업 모드** — 복잡한 P0 작업에 대해 두 에이전트를 동시 할당. 하나는 구현, 하나는 테스트 작성. assignments에 `pair: [agent_id]` 필드로 연결

---

## P3 - 나중에

### 확장성

- [ ] **에이전트 동적 스케일링** — 작업 큐 길이에 따라 docker-compose scale 명령으로 에이전트 수 자동 조절. 오케스트레이터가 `scripts/scale-agents.sh {up|down} {count}` 호출
- [ ] **멀티 리포지토리 지원** — 하나의 에이전트 팀이 여러 리포지토리를 관리. `repos.yml`에 리포지토리 목록, 각 리포에 독립된 BACKLOG/PROGRESS
- [ ] **에이전트 핫스왑** — 에이전트 역할을 런타임에 변경. 오케스트레이터가 `assignments/{agent_id}.md`에 `role_override: quality`를 써서 일시적으로 역할 변경

### 고급 통신

- [ ] **Redis Pub/Sub 기반 실시간 메시지** — git 파일 기반 통신을 Redis로 대체/보완. 에이전트가 구독하는 채널: `broadcast`, `role:{역할}`, `agent:{agent_id}`. 메시지 지속성을 위해 Redis Streams 사용
- [ ] **이벤트 소싱 패턴** — 모든 에이전트 활동을 이벤트 로그(`events/`)에 기록. 이벤트 타입: `task.started`, `task.completed`, `test.failed`, `review.requested`. 대시보드가 이벤트 로그를 리플레이하여 상태 재구성

### 지능화

- [ ] **작업 예측 및 자동 스케줄링** — 과거 작업 이력 기반으로 예상 소요 시간 추정. 의존성 그래프 기반 최적 실행 순서 계산(크리티컬 패스). 오케스트레이터가 간트 차트 형태의 `SCHEDULE.md` 생성
- [ ] **자동 회고 시스템** — 주간 단위로 `retrospectives/` 디렉토리에 자동 회고 기록: 목표 달성률, 병목 지점 분석, 자주 실패하는 패턴, 에이전트 효율성 랭킹. 오케스트레이터가 회고 결과를 다음 주 작업 분배에 반영
- [ ] **외부 시스템 연동** — GitHub Issues/PR 자동 생성, Slack/Discord 알림, Jira 티켓 동기화. `integrations/` 디렉토리에 어댑터 패턴으로 구현
