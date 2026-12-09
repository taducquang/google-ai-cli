FROM node:24-trixie-slim

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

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

# 1. Install Google Cloud CLI (gcloud) & GitHub CLI (gh)
RUN curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
        | gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
        > /etc/apt/sources.list.d/google-cloud-sdk.list \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        -o /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && CLOUDSDK_SKIP_PY_COMPILATION=1 apt-get install -y --no-install-recommends google-cloud-cli gh \
    && rm -rf /var/lib/apt/lists/*

# 2. Install uv globally
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/

# 3. Create non-root developer user (re-map built-in 'node' uid 1000 -> 'dev')
#    and preserve /opt/cli-tools/bin in login shells (e.g., tmux, bash -l)
RUN usermod -l dev -d /home/dev -m node \
    && groupmod -n dev node \
    && echo "dev ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/dev \
    && chmod 0440 /etc/sudoers.d/dev \
    && printf 'export PATH="/opt/cli-tools/bin:$HOME/.local/bin:$PATH"\n' > /etc/profile.d/cli-tools.sh \
    && chmod 0644 /etc/profile.d/cli-tools.sh \
    && mkdir -p /workspace /opt/cli-tools/bin \
    && chown -R dev:dev /home/dev /workspace /opt/cli-tools

# 4. Install Antigravity CLI (agy) & Google Colab CLI (colab) under /opt/cli-tools
#    so mounting a persistent volume on /home/dev never hides installed binaries or runtimes.
USER dev
ENV HOME=/home/dev \
    UV_TOOL_DIR=/opt/cli-tools/uv-tools \
    UV_TOOL_BIN_DIR=/opt/cli-tools/bin \
    UV_PYTHON_INSTALL_DIR=/opt/cli-tools/uv-python \
    PATH="/opt/cli-tools/bin:/home/dev/.local/bin:${PATH}"

RUN curl -fsSL https://antigravity.google/cli/install.sh | bash -s -- --dir /opt/cli-tools/bin \
    && UV_CACHE_DIR=/tmp/uv-cache uv tool install google-colab-cli \
    && rm -rf /tmp/uv-cache /home/dev/.cache

COPY --chown=dev:dev --chmod=755 entrypoint.sh /opt/cli-tools/bin/entrypoint.sh

ENV AGY_TOOL_PERMISSION=always-proceed

WORKDIR /workspace
ENTRYPOINT ["/usr/bin/tini", "--", "/opt/cli-tools/bin/entrypoint.sh"]
CMD ["sleep", "infinity"]
