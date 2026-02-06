#!/bin/bash
# summarize-results.sh - 여러 테스트 실행의 결과를 집계
#
# 블로그 원칙: "집계 요약 통계를 미리 계산해 두면
# Claude가 다시 계산할 필요가 없어 도움이 됩니다."
#
# 용도: CI에서 전체 테스트 후 또는 에이전트가 상태 확인 시

set -euo pipefail

RESULTS_DIR="${1:-test_results}"
SUMMARY="$RESULTS_DIR/SUMMARY.txt"

if [ ! -f "$SUMMARY" ]; then
    echo "No summary found. Run ./scripts/run-tests.sh first."
    exit 1
fi

echo "========================================="
echo "  AGGREGATE TEST REPORT"
echo "  Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
echo "========================================="
echo ""

# 기본 요약
cat "$SUMMARY"
echo ""

# 실패 패턴 분석 (Claude가 직접 분석할 필요 없도록 미리 계산)
if grep -q "^ERROR" "$SUMMARY"; then
    echo "========================================="
    echo "  FAILURE PATTERN ANALYSIS"
    echo "========================================="
    echo ""
    
    # 가장 흔한 에러 유형
    echo "Most common error patterns:"
    grep "^ERROR" "$SUMMARY" | \
        sed 's/ERROR [^:]*: //' | \
        sort | uniq -c | sort -rn | head -10 | \
        while read count pattern; do
            echo "  ($count) $pattern"
        done
    echo ""
    
    # 영향받는 모듈/영역 (테스트 이름에서 추출)
    echo "Affected areas (by test name prefix):"
    grep "^ERROR" "$SUMMARY" | \
        sed 's/ERROR test_\([^_]*\).*/\1/' | \
        sort | uniq -c | sort -rn | head -10 | \
        while read count area; do
            echo "  ($count) $area"
        done
    echo ""
fi

# 최근 추세 (이전 summary가 있으면)
PREV_SUMMARY="$RESULTS_DIR/SUMMARY.prev.txt"
if [ -f "$PREV_SUMMARY" ]; then
    echo "========================================="
    echo "  TREND (vs previous run)"
    echo "========================================="
    
    prev_pass=$(grep "^PASS:" "$PREV_SUMMARY" | grep -o '[0-9]*' | head -1)
    curr_pass=$(grep "^PASS:" "$SUMMARY" | grep -o '[0-9]*' | head -1)
    prev_fail=$(grep "^FAIL:" "$PREV_SUMMARY" | grep -o '[0-9]*' | head -1)
    curr_fail=$(grep "^FAIL:" "$SUMMARY" | grep -o '[0-9]*' | head -1)
    
    pass_diff=$((curr_pass - prev_pass))
    fail_diff=$((curr_fail - prev_fail))
    
    if [ $pass_diff -ge 0 ]; then
        echo "  PASS: $prev_pass → $curr_pass (+$pass_diff)"
    else
        echo "  PASS: $prev_pass → $curr_pass ($pass_diff) ⚠️ REGRESSION"
    fi
    
    if [ $fail_diff -le 0 ]; then
        echo "  FAIL: $prev_fail → $curr_fail ($fail_diff)"
    else
        echo "  FAIL: $prev_fail → $curr_fail (+$fail_diff) ⚠️ NEW FAILURES"
    fi
    echo ""
fi

# 현재 summary를 prev로 백업 (다음 비교용)
cp "$SUMMARY" "$PREV_SUMMARY"
