#!/usr/bin/env bash
set -euo pipefail

# Ensure Antigravity CLI defaults to Turbo mode ("always-proceed") inside the
# isolated container, without clobbering any existing user settings in the
# persistent /home/dev volume. Set AGY_TOOL_PERMISSION to override (or empty
# string to leave settings.json untouched).
TOOL_PERMISSION="${AGY_TOOL_PERMISSION-always-proceed}"
SETTINGS_DIR="${HOME}/.gemini/antigravity-cli"
SETTINGS_FILE="${SETTINGS_DIR}/settings.json"

if [ -n "${TOOL_PERMISSION}" ]; then
  mkdir -p "${SETTINGS_DIR}"
  python3 - "${SETTINGS_FILE}" "${TOOL_PERMISSION}" <<'PY'
import json
import os
import sys
from pathlib import Path

path = Path(sys.argv[1])
perm = sys.argv[2]

data = {}
if path.is_file():
    try:
        loaded = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            data = loaded
    except Exception:
        data = {}

changed = False
if "toolPermission" not in data:
    data["toolPermission"] = perm
    changed = True

trusted = data.get("trustedWorkspaces")
if not isinstance(trusted, list):
    data["trustedWorkspaces"] = ["/workspace"]
    changed = True
elif "/workspace" not in trusted:
    trusted.append("/workspace")
    changed = True

if changed or not path.is_file():
    tmp = path.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp, path)
PY
fi

exec "$@"
