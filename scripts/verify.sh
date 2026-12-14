#!/usr/bin/env bash
#
# scripts/verify.sh - canonical acceptance entry for this repository.
# Forwards all arguments to tools/verify.sh. Kept separate because agent
# verification harnesses allow-list `bash scripts/verify.sh`.
set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd) || exit 1
exec bash "${SCRIPT_DIR}/../tools/verify.sh" "$@"
