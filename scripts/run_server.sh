#!/usr/bin/env bash
# Starts the ReRack server on this Mac, from any folder. PORT changes the port.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
# The key lives in the main repo folder, which a worktree does not have a copy of.
main="$(cd "$(git -C "$here" rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
env_file=()
if [ -f "$main/.env" ]; then env_file=(--env-file .env); fi

# uv splits --env-file on spaces, so run from the main folder and pass the short name.
# -q matters: uv otherwise prints a .env line it cannot parse, key and all.
cd "$main"
server="$here/../server"
exec uv run -q --project "$server" ${env_file[@]+"${env_file[@]}"} \
  uvicorn rerack.app:app --app-dir "$server" --host 127.0.0.1 --port "${PORT:-8000}" --workers 1
