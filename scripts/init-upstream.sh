#!/bin/bash
# init-upstream.sh - bare git repo 초기화 및 초기 파일 커밋
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
UPSTREAM_DIR="$PROJECT_DIR/upstream.git"

if [ -d "$UPSTREAM_DIR" ]; then
    echo "upstream.git already exists. Remove it first if you want to reinitialize."
    exit 1
fi

echo "=== Initializing bare upstream repo ==="
git init --bare "$UPSTREAM_DIR"

echo "=== Cloning to temp directory for initial commit ==="
TEMP_DIR=$(mktemp -d)
git clone "$UPSTREAM_DIR" "$TEMP_DIR/repo"
cd "$TEMP_DIR/repo"

# 프로젝트 파일 복사
for f in README.md PROGRESS.md BACKLOG.md FAILED_APPROACHES.md \
         ARCHITECTURE_DECISIONS.md AGENT_PROMPT.md \
         AGENT_PROMPT_quality.md AGENT_PROMPT_test.md AGENT_PROMPT_docs.md; do
    if [ -f "$PROJECT_DIR/$f" ]; then
        cp "$PROJECT_DIR/$f" .
    fi
done

# scripts 복사
mkdir -p scripts
cp "$PROJECT_DIR/scripts/run-tests.sh" scripts/
chmod +x scripts/run-tests.sh

if [ -f "$PROJECT_DIR/scripts/summarize-results.sh" ]; then
    cp "$PROJECT_DIR/scripts/summarize-results.sh" scripts/
    chmod +x scripts/summarize-results.sh
fi

# 빈 디렉토리 구조
mkdir -p current_tasks messages agent_logs tests test_results
touch current_tasks/.gitkeep
touch messages/.gitkeep
touch agent_logs/.gitkeep
touch tests/.gitkeep
touch test_results/.gitkeep

# .gitignore
cat > .gitignore << 'EOF'
# 로그 파일은 너무 커질 수 있으므로 선택적으로
# agent_logs/*.log

# OS
.DS_Store
Thumbs.db

# IDE
.vscode/
.idea/
EOF

# 초기 커밋
git add -A
git commit -m "init: agent team framework"
git push origin main

# 정리
cd /
rm -rf "$TEMP_DIR"

echo ""
echo "=== Done ==="
echo "Upstream repo initialized at: $UPSTREAM_DIR"
echo ""
echo "Next steps:"
echo "  1. Add your project code and tests"
echo "  2. Update BACKLOG.md with initial tasks"
echo "  3. Set ANTHROPIC_API_KEY"
echo "  4. Run: docker compose up --build -d"
