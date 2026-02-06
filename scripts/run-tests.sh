#!/bin/bash
# run-tests.sh - 에이전트용 테스트 하네스
#
# 설계 원칙 (블로그에서 강조한 것들):
# 1. stdout에 수천 줄을 뱉지 않는다 (컨텍스트 윈도우 오염 방지)
# 2. 요약 통계를 미리 계산한다 (Claude가 다시 세지 않아도 되게)
# 3. ERROR는 grep 가능하게 한 줄로 (ERROR [테스트명]: [이유])
# 4. --fast 옵션으로 샘플만 실행 (시간 감각 없는 Claude를 위해)

set -euo pipefail

# === 설정 ===
TEST_DIR="tests"
RESULTS_DIR="test_results"
SUMMARY_FILE="$RESULTS_DIR/SUMMARY.txt"
DETAIL_LOG="$RESULTS_DIR/detail.log"
FAST_MODE=false
SAMPLE_PERCENT=10
SEED="${AGENT_SEED:-$RANDOM}"  # 에이전트별 결정적, VM간 랜덤

# === 인자 파싱 ===
while [[ $# -gt 0 ]]; do
    case $1 in
        --fast)
            FAST_MODE=true
            shift
            ;;
        --sample)
            SAMPLE_PERCENT="$2"
            shift 2
            ;;
        --seed)
            SEED="$2"
            shift 2
            ;;
        --full)
            FAST_MODE=false
            shift
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--fast] [--sample N] [--seed N] [--full]"
            exit 1
            ;;
    esac
done

mkdir -p "$RESULTS_DIR"

# === 테스트 파일 수집 ===
if [ ! -d "$TEST_DIR" ]; then
    echo "ERROR: Test directory '$TEST_DIR' not found"
    exit 1
fi

ALL_TESTS=$(find "$TEST_DIR" -name "test_*.sh" -o -name "test_*.py" | sort)
TOTAL_COUNT=$(echo "$ALL_TESTS" | grep -c . || echo 0)

if [ "$TOTAL_COUNT" -eq 0 ]; then
    echo "WARNING: No tests found in $TEST_DIR"
    cat > "$SUMMARY_FILE" << EOF
=== TEST SUMMARY ===
TOTAL: 0
PASS:  0 (0%)
FAIL:  0 (0%)
SKIP:  0

NO TESTS FOUND. Add test files to $TEST_DIR/
EOF
    cat "$SUMMARY_FILE"
    exit 0
fi

# === --fast 모드: 샘플링 ===
if [ "$FAST_MODE" = true ]; then
    # 결정적 샘플: 같은 시드 → 같은 테스트 세트 (에이전트별 재현 가능)
    TESTS=$(echo "$ALL_TESTS" | awk -v seed="$SEED" -v pct="$SAMPLE_PERCENT" \
        'BEGIN{srand(seed)} {if(rand()*100 < pct) print}')
    
    # 최소 1개는 실행
    if [ -z "$TESTS" ]; then
        TESTS=$(echo "$ALL_TESTS" | head -1)
    fi
    
    SAMPLE_COUNT=$(echo "$TESTS" | grep -c . || echo 0)
else
    TESTS="$ALL_TESTS"
    SAMPLE_COUNT="$TOTAL_COUNT"
fi

# === 테스트 실행 ===
PASS=0
FAIL=0
SKIP=0
ERRORS=""

# 상세 로그는 파일로 (stdout 오염 방지)
> "$DETAIL_LOG"

for test_file in $TESTS; do
    test_name=$(basename "$test_file" | sed 's/\.[^.]*$//')
    
    # 테스트 실행 (타임아웃 60초)
    set +e
    output=$(timeout 60 bash "$test_file" 2>&1)
    exit_code=$?
    set -e
    
    # 상세 결과는 로그 파일에만
    echo "--- $test_name (exit: $exit_code) ---" >> "$DETAIL_LOG"
    echo "$output" >> "$DETAIL_LOG"
    echo "" >> "$DETAIL_LOG"
    
    if [ $exit_code -eq 0 ]; then
        PASS=$((PASS + 1))
    elif [ $exit_code -eq 77 ]; then
        # exit 77 = skip (autotools 관례)
        SKIP=$((SKIP + 1))
    else
        FAIL=$((FAIL + 1))
        # ERROR 줄: grep 가능하게 한 줄로, 이유 포함
        # output의 마지막 줄을 이유로 사용 (보통 assertion message)
        reason=$(echo "$output" | tail -1 | head -c 120)
        if [ $exit_code -eq 124 ]; then
            reason="TIMEOUT after 60s"
        fi
        ERRORS="${ERRORS}ERROR ${test_name}: ${reason}\n"
    fi
done

# === 요약 통계 미리 계산 ===
RUN=$((PASS + FAIL + SKIP))
if [ $RUN -gt 0 ]; then
    PASS_PCT=$(awk "BEGIN{printf \"%.1f\", ($PASS/$RUN)*100}")
    FAIL_PCT=$(awk "BEGIN{printf \"%.1f\", ($FAIL/$RUN)*100}")
else
    PASS_PCT="0.0"
    FAIL_PCT="0.0"
fi

# === SUMMARY.txt 생성 ===
cat > "$SUMMARY_FILE" << EOF
=== TEST SUMMARY ===
TOTAL: ${RUN}$(if [ "$FAST_MODE" = true ]; then echo " (sampled ${SAMPLE_PERCENT}% of ${TOTAL_COUNT}, seed=${SEED})"; fi)
PASS:  ${PASS} (${PASS_PCT}%)
FAIL:  ${FAIL} (${FAIL_PCT}%)
SKIP:  ${SKIP}
EOF

if [ -n "$ERRORS" ]; then
    echo "" >> "$SUMMARY_FILE"
    echo "FAILING TESTS:" >> "$SUMMARY_FILE"
    echo -e "$ERRORS" | head -50 >> "$SUMMARY_FILE"  # 최대 50개만 (컨텍스트 보호)
    
    if [ $FAIL -gt 50 ]; then
        echo "... and $((FAIL - 50)) more failures (see detail.log)" >> "$SUMMARY_FILE"
    fi
fi

echo "" >> "$SUMMARY_FILE"
echo "Detail log: ${DETAIL_LOG}" >> "$SUMMARY_FILE"

# === stdout에는 요약만 출력 (핵심!) ===
cat "$SUMMARY_FILE"
