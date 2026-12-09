# google-ai-cli

Lightweight, multi-architecture (`linux/amd64` & `linux/arm64`) always-on Docker container bundling Google's AI and Cloud developer CLIs for VPS, Dokploy, and headless remote servers—with persistent home and workspace volumes so OAuth sessions and projects survive rebuilds.

## Bundled CLIs & Tools

- **Antigravity CLI (`agy`)** — installed via official `https://antigravity.google/cli/install.sh`
- **Google Colab CLI (`colab`)** — installed via `google-colab-cli` (`uv tool`)
- **Google Cloud CLI (`gcloud`)** — installed via Google's official `google-cloud-cli` apt repository (GCP, Vertex AI, and headless ADC auth for Colab/Antigravity)
- **GitHub CLI (`gh`)** — installed via GitHub's official apt repository (supports `GH_TOKEN` / `GITHUB_TOKEN`, automatic `gh auth setup-git`, and optional `GIT_USER_NAME` / `GIT_USER_EMAIL`)
- **Utilities** — `node` 24 LTS (Debian 13 Trixie), `python3` (3.13), `uv`, `git`, `tmux`, `ripgrep`, `jq`, `curl`, `openssh-client`, `tini`, running as non-root user `dev` (UID `1000`, passwordless `sudo`)

All CLI binaries live outside `/home/dev` (in `/opt/cli-tools/bin`, `/usr/local/bin`, and `/usr/bin`), so mounting a persistent Docker volume on `/home/dev` keeps OAuth credentials and configs across rebuilds without shadowing installed binaries.

## Quick Start

```bash
docker compose up -d --build
docker compose exec google-ai-cli bash
```

Verify all CLIs are installed:

```bash
gcloud --version
agy --version
colab --help
```

## Logging In with Google (Headless / VPS / Remote Server)

`docker-compose.yml` pre-sets `SSH_CONNECTION` and `NO_BROWSER=true` so the CLIs detect a headless environment and print copy-paste OAuth URLs instead of trying to open a browser inside the container. Every credential file is stored under `/home/dev` (backed by the `ai-cli-home` volume), so you only need to sign in once.

### 1. Google Cloud CLI (`gcloud`)

Sign in here first if you also plan to use **Google Colab CLI** in headless mode or Vertex AI / GCP Application Default Credentials (ADC).

**Standard Google Account login:**

```bash
gcloud auth login --no-launch-browser
```

1. Copy the printed URL and open it in a browser on your local machine.
2. Sign in with your Google Account and approve access.
3. Copy the verification code shown in the browser and paste it back into the container terminal.
4. *(Optional)* Set your default GCP project:
   ```bash
   gcloud config set project YOUR_PROJECT_ID
   ```

**Application Default Credentials (ADC) — required for headless `colab` (and optional for Vertex AI / `agy`):**

```bash
gcloud auth application-default login --no-launch-browser \
  --scopes=openid,https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/userinfo.email,https://www.googleapis.com/auth/userinfo.profile,https://www.googleapis.com/auth/colaboratory,https://www.googleapis.com/auth/drive.file
```

Follow the same copy-URL -> sign in on local browser -> paste verification code loop.

---

### 2. Antigravity CLI (`agy`)

Launch `agy` inside the container:

```bash
agy
```

1. Select **Google OAuth** for a personal Google Account (or **Use a Google Cloud project** for enterprise / pay-as-you-go billing).
2. Because `SSH_CONNECTION` is pre-set, `agy` starts its remote SSH OAuth flow and prints a unique authorization URL.
3. Copy the URL into your local browser and sign in with your Google Account.
4. Copy the displayed alphanumeric authorization code and paste it back into the terminal prompt.

**Remote Control (control this container from Antigravity web/desktop at `https://antigravity.google.com`):**

- **Always-on background daemon:**
  ```bash
  agy remote-control start
  agy remote-control status
  ```
- **Interactive session** (run inside `tmux` so it survives terminal disconnects):
  ```bash
  agy --remote-control
  ```

> **Turbo mode by default:** On first boot, `/opt/cli-tools/bin/entrypoint.sh` seeds `/home/dev/.gemini/antigravity-cli/settings.json` with `"toolPermission": "always-proceed"` (Turbo mode) and trusts `/workspace` so `agy` runs commands and edits without interactive approval prompts inside the isolated container. Override with `AGY_TOOL_PERMISSION` (e.g. `request-review` or `proceed-in-sandbox`), or edit `settings.json` / run `/config` in `agy`.
>
> **Alternatives:** You can also authenticate `agy` with GCP ADC (`export AGY_ADC_AUTH=true`) or a Gemini API key (`"modelProvider": "gemini"` in `~/.gemini/antigravity-cli/settings.json` with `GEMINI_API_KEY` exported).

---

### 3. Google Colab CLI (`colab`)

The default `colab` OAuth2 flow expects a local desktop browser and keyring. In a headless container, authenticate via **ADC (`--auth=adc`)** using the `gcloud auth application-default login` command from [Step 1](#1-google-cloud-cli-gcloud):

```bash
colab --auth=adc whoami
colab --auth=adc new -s my-session
colab --auth=adc ssh -s my-session
```

> **Tip:** Add `alias colab='colab --auth=adc'` to `/home/dev/.bashrc` so every `colab` command uses ADC automatically (persisted in `ai-cli-home`).

## Persistence & Long-Running Sessions

- **Keep sessions alive with `tmux`:** Run long-lived agent sessions inside `tmux` (`tmux new -s agy`, detach with `Ctrl+B D`, reattach with `tmux attach -t agy`) so they stay running after you close your SSH or Dokploy terminal.
- **Persistent volumes:**
  - `ai-cli-home` -> `/home/dev` stores all credentials (`~/.config/gcloud/`, `~/.gemini/`) and shell configs (`~/.bashrc`).
  - `ai-cli-workspace` -> `/workspace` stores your repositories and project files.
