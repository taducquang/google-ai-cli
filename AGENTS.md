# AGENTS.md

Guidance for AI coding agents working in the `google-ai-cli` repository.

## Project Purpose

`google-ai-cli` is a lightweight, multi-architecture (`linux/amd64` and `linux/arm64`) always-on Docker container bundling Google's AI and Cloud developer CLIs for VPS, Dokploy, and headless remote-server workflows. It keeps OAuth credentials and user projects persistent across container rebuilds via Docker volumes.

## Repository Layout

- `Dockerfile` — Debian Trixie (`node:24-trixie-slim`) image installing `gcloud`, `agy`, `colab`, `uv`, and core CLI utilities.
- `entrypoint.sh` — Startup wrapper under `/opt/cli-tools/bin/entrypoint.sh` that seeds `/home/dev/.gemini/antigravity-cli/settings.json` with `"toolPermission": "always-proceed"` (Turbo mode, overridable via `AGY_TOOL_PERMISSION`) and trusts `/workspace` without overwriting existing user preferences.
- `docker-compose.yml` — Service definition with persistent `ai-cli-home` (`/home/dev`) and `ai-cli-workspace` (`/workspace`) volumes plus headless OAuth and Turbo-mode environment variables.
- `README.md` — Project overview, quick start, and step-by-step headless Google login guide for each CLI.
- `.dockerignore` / `.gitignore` — Build context and git exclusions.

## Architecture Invariants (Do Not Break)

1. **Never install CLI binaries or tool runtimes exclusively inside `/home/dev`.**
   - `/home/dev` is mounted as a persistent Docker volume (`ai-cli-home`), which shadows any image-layer files placed under `/home/dev` on first mount.
   - Place binaries in `/usr/bin`, `/usr/local/bin`, or `/opt/cli-tools/bin`, keep `UV_TOOL_DIR` / `UV_TOOL_BIN_DIR` / `UV_PYTHON_INSTALL_DIR` under `/opt/cli-tools`, and preserve `/etc/profile.d/cli-tools.sh` so login shells (`tmux`, `bash -l`) keep `/opt/cli-tools/bin` in `PATH`.
2. **Maintain `linux/amd64` and `linux/arm64` compatibility.**
   - Any apt packages, installer scripts, or downloaded binaries added to `Dockerfile` must work natively on both architectures.
3. **Preserve the non-root `dev` user (UID 1000).**
   - The base image's `node` user (UID 1000) is renamed to `dev` with passwordless `sudo` and ownership of `/home/dev`, `/workspace`, and `/opt/cli-tools`.
4. **Preserve headless OAuth environment defaults.**
   - `docker-compose.yml` sets `SSH_CONNECTION` and `NO_BROWSER=true` so Google CLIs detect a headless/remote session and output copy-paste OAuth URLs rather than trying to open a local browser.
5. **Keep the container always-on and clean under PID 1.**
   - Keep `ENTRYPOINT ["/usr/bin/tini", "--", "/opt/cli-tools/bin/entrypoint.sh"]` (with `exec "$@"`) and `CMD ["sleep", "infinity"]` so `docker compose exec` and `tmux` sessions behave cleanly while seeding `agy` Turbo mode on boot.
6. **Keep `docker-compose.yml` Dokploy-safe.**
   - Do not hardcode `container_name` (Dokploy manages container naming dynamically during redeploys) and keep the named volumes `ai-cli-home` and `ai-cli-workspace` unchanged so existing persistent state is preserved.

## Bundled CLIs & Credential Paths

All credential and config directories live inside `/home/dev` (persisted by the `ai-cli-home` volume):

| CLI | Binary Location | Install Source | Persisted Config / Auth |
| --- | --- | --- | --- |
| `gcloud` | `/usr/bin/gcloud` | `google-cloud-cli` (Google Cloud apt repo) | `/home/dev/.config/gcloud/` |
| `agy` | `/opt/cli-tools/bin/agy` | `https://antigravity.google/cli/install.sh` | `/home/dev/.gemini/` |
| `colab` | `/opt/cli-tools/bin/colab` | `google-colab-cli` (`uv tool`) | Uses `gcloud` ADC (`--auth=adc`) in headless containers |

## Editing & Verification Guidelines

- Keep `apt-get` package lists sorted alphabetically and remove `/var/lib/apt/lists/*` in the same `RUN` layer.
- When adding, removing, or changing a bundled CLI, update `Dockerfile`, `README.md` (including its headless login instructions), and this `AGENTS.md`.
- Never commit `.env` files, API keys, OAuth tokens, or credential dumps.
- Before pushing changes, validate configuration and (when Docker is available) build and smoke-test the container:
  ```bash
  docker compose config
  docker compose build
  docker compose run --rm google-ai-cli bash -lc 'gcloud --version && agy --version && colab --help'
  ```
