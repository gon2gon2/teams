FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

# 기본 도구
RUN apt-get update && apt-get install -y \
    git \
    curl \
    build-essential \
    jq \
    grep \
    && rm -rf /var/lib/apt/lists/*

# Node.js (Claude Code 의존성)
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
    && apt-get install -y nodejs \
    && rm -rf /var/lib/apt/lists/*

# Claude Code CLI
RUN npm install -g @anthropic-ai/claude-code

# git 설정
RUN git config --global user.name "claude-agent" \
    && git config --global user.email "agent@local" \
    && git config --global pull.rebase true

WORKDIR /workspace

COPY agent-entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
