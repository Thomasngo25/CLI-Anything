#!/bin/bash
# ABOUTME: SessionStart hook that installs the CLI-Anything harnesses for cloud sessions.
# ABOUTME: Each install is skipped unless its manifests or this hook have changed since it last succeeded.
set -euo pipefail

if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-.}"

python_harnesses=(jumpserver mubu n8n nslogger unimol_tools zotero)

# The Python harnesses install into the system Python, so the check lives in its package directory
pyhashes="$(python3 -I -c 'import sysconfig; print(sysconfig.get_path("purelib"))')/.session-start-cli-anything.sha256"
pymanifests=(.claude/hooks/session-start.sh)
pyargs=(pytest)
for h in "${python_harnesses[@]}"; do
  pymanifests+=("$h/agent-harness/pyproject.toml")
  pyargs+=(-e "./$h/agent-harness")
done
if ! sha256sum --check --status "$pyhashes" 2>/dev/null; then
  # Delete the old hashes first, so a failed install runs again next time
  rm -f "$pyhashes"

  # Editable installs, so the working tree is what gets tested. The unimol_tools backend extra is not installed.
  python3 -m pip install "${pyargs[@]}"

  # List this script and every file that decides what gets installed
  sha256sum "${pymanifests[@]}" > "$pyhashes"
fi

# The sketch harness is a Node package with its own lockfile, checked inside its node_modules
nodehashes=sketch/agent-harness/node_modules/.session-start.sha256
if ! sha256sum --check --status "$nodehashes" 2>/dev/null; then
  rm -f "$nodehashes"

  (cd sketch/agent-harness && npm ci)

  sha256sum .claude/hooks/session-start.sh sketch/agent-harness/package.json sketch/agent-harness/package-lock.json > "$nodehashes"
fi
