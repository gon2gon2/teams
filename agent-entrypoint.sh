#!/bin/bash
set -euo pipefail

AGENT_ID="${AGENT_ID:-agent_$(hostname | tail -c 7)}"
AGENT_ROLE="${AGENT_ROLE:-general}"
MAX_RETRIES=5

log() {
    echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] [$AGENT_ID] $*"
}

# upstream에서 클론
log "Cloning from upstream..."
git clone /upstream /workspace/repo
cd /workspace/repo

# 에이전트별 git identity
git config user.name "$AGENT_ID"
git config user.email "${AGENT_ID}@agent.local"

mkdir -p agent_logs

log "Starting agent loop (role: $AGENT_ROLE)"

SESSION=0
while true; do
    SESSION=$((SESSION + 1))
    COMMIT=$(git rev-parse --short=6 HEAD 2>/dev/null || echo "000000")
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    LOGFILE="agent_logs/${AGENT_ID}_session${SESSION}_${COMMIT}_${TIMESTAMP}.log"

    log "=== Session $SESSION starting (HEAD: $COMMIT) ==="

    # 최신 코드 가져오기 (실패해도 계속)
    git pull origin main --rebase 2>/dev/null || git pull origin main || true

    # 역할별 프롬프트 선택
    PROMPT_FILE="AGENT_PROMPT.md"
    if [ -f "AGENT_PROMPT_${AGENT_ROLE}.md" ]; then
        PROMPT_FILE="AGENT_PROMPT_${AGENT_ROLE}.md"
    fi

    # Claude Code 실행
    RETRY=0
    while [ $RETRY -lt $MAX_RETRIES ]; do
        if claude --dangerously-skip-permissions \
                  -p "$(cat "$PROMPT_FILE")" \
                  --model claude-opus-4-6 &> "$LOGFILE"; then
            log "Session $SESSION completed successfully"
            break
        else
            RETRY=$((RETRY + 1))
            log "Session $SESSION failed (attempt $RETRY/$MAX_RETRIES)"
            sleep $((RETRY * 10))  # 백오프
        fi
    done

    # 세션 후 정리: 남아있는 잠금 파일 확인
    # (Claude가 잠금 해제를 잊었을 수 있음)
    for lockfile in current_tasks/${AGENT_ID}_*.txt; do
        if [ -f "$lockfile" ]; then
            log "WARNING: Stale lock found: $lockfile (removing)"
            git rm "$lockfile" 2>/dev/null || rm -f "$lockfile"
            git commit -m "cleanup: remove stale lock $lockfile" 2>/dev/null || true
            git push origin main 2>/dev/null || true
        fi
    done

    log "=== Session $SESSION ended ==="
    sleep 5  # 세션 간 짧은 대기
done
