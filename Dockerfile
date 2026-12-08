FROM node:22-bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
    apt-transport-https \
    bash \
    ca-certificates \
    curl \
    git \
    gnupg \
    jq \
    less \
    openssh-client \
    procps \
    python3 \
    python3-venv \
    ripgrep \
    sudo \
    tini \
    tmux \
    unzip \
    xz-utils \
    && rm -rf /var/lib/apt/lists/*

# 1. Install Google Cloud CLI (gcloud)
RUN curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
        | gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
        > /etc/apt/sources.list.d/google-cloud-sdk.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends google-cloud-cli \
    && rm -rf /var/lib/apt/lists/*

# 2. Install Gemini CLI globally
RUN npm install -g @google/gemini-cli && npm cache clean --force

# 3. Install uv globally
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/

# 4. Create non-root developer user (re-map built-in 'node' uid 1000 -> 'dev')
RUN usermod -l dev -d /home/dev -m node \
    && groupmod -n dev node \
    && echo "dev ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/dev \
    && chmod 0440 /etc/sudoers.d/dev \
    && mkdir -p /workspace /opt/cli-tools \
    && chown -R dev:dev /home/dev /workspace /opt/cli-tools

# 5. Install Antigravity CLI (agy) & Google Colab CLI (colab) under /opt/cli-tools
#    so mounting a persistent volume on /home/dev never hides installed binaries.
USER dev
ENV HOME=/home/dev \
    UV_TOOL_DIR=/opt/cli-tools/uv-tools \
    UV_TOOL_BIN_DIR=/opt/cli-tools/bin \
    PATH="/opt/cli-tools/bin:/home/dev/.local/bin:${PATH}"

RUN mkdir -p /opt/cli-tools/bin \
    && curl -fsSL https://antigravity.google/cli/install.sh | bash \
    && if [ -x /home/dev/.local/bin/agy ]; then cp -a /home/dev/.local/bin/agy /opt/cli-tools/bin/agy; fi \
    && uv tool install google-colab-cli

WORKDIR /workspace
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["sleep", "infinity"]
