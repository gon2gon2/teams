# Agent Team Framework

병렬 Claude 에이전트 팀을 위한 자율 개발 프레임워크.
Nicholas Carlini의 "Building a C compiler with a team of parallel Claudes" 블로그 구조를 기반으로 합니다.

## 구조

```
agent-team/
├── README.md                  # 이 파일 (프로젝트 개요)
├── PROGRESS.md                # 전체 진행 상황 (에이전트가 매 세션 업데이트)
├── FAILED_APPROACHES.md       # 실패한 접근법 기록 (중복 시도 방지)
├── BACKLOG.md                 # 우선순위별 작업 목록
├── ARCHITECTURE_DECISIONS.md  # 주요 설계 결정 기록
├── AGENT_PROMPT.md            # 일반 에이전트 프롬프트
├── Dockerfile                 # 에이전트 컨테이너 이미지
├── docker-compose.yml         # 병렬 에이전트 실행
├── agent-entrypoint.sh        # 컨테이너 내부 무한루프
├── scripts/
│   ├── init-upstream.sh       # bare git repo 초기화
│   ├── run-tests.sh           # 테스트 하네스 (에이전트용)
│   └── summarize-results.sh   # 테스트 결과 집계 요약
├── current_tasks/             # 에이전트 작업 잠금 파일
├── messages/                  # 에이전트 간 메시지
└── agent_logs/                # 세션 로그
```

## 빠른 시작

```bash
# 1. upstream bare repo 초기화
./scripts/init-upstream.sh

# 2. API 키 설정
export ANTHROPIC_API_KEY=sk-ant-...

# 3. 에이전트 실행 (기본 4개)
docker compose up --build -d

# 4. 로그 확인
docker compose logs -f agent1
```

## 핵심 원칙

1. **모든 상태는 파일로 존재한다** - Claude는 매 세션마다 새로 시작하므로, README/PROGRESS/BACKLOG를 읽어서 상황을 파악한다.
2. **테스트가 방향을 잡아준다** - run-tests.sh가 현재 뭐가 깨졌는지 알려주고, 에이전트는 이를 기반으로 작업을 선택한다.
3. **잠금으로 중복 방지** - current_tasks/ 디렉토리의 파일로 작업을 선점하고, git push 충돌로 동시 선점을 방지한다.
4. **실패를 기록한다** - FAILED_APPROACHES.md에 시도했지만 안 된 방법을 기록해서 다른 에이전트가 같은 실수를 반복하지 않게 한다.
