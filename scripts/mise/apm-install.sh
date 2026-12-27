#!/usr/bin/env bash
# Purpose:
#   カレント（または指定ルート）の apm.yml を、credential 付き git rewrite を
#   外した状態で apm install する。
#
# Example:
#   bash scripts/mise/apm-install.sh
#   mise run apm:install
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

if [[ -n "${CURSOR_WORKSPACE:-}" && -d "${CURSOR_WORKSPACE}" ]]; then
  ROOT="${CURSOR_WORKSPACE}"
elif [[ -f "${PWD}/apm.yml" || -f "${PWD}/.mise.toml" ]]; then
  ROOT="${PWD}"
fi

cd "${ROOT}"

export MISE_DATA_DIR="${MISE_DATA_DIR:-/opt/mise}"
export MISE_CONFIG_DIR="${MISE_CONFIG_DIR:-/opt/mise}"
export MISE_CACHE_DIR="${MISE_CACHE_DIR:-/opt/mise/cache}"
export MISE_TRUSTED_CONFIG_PATHS="${MISE_TRUSTED_CONFIG_PATHS:-/workspace:${ROOT}:/opt/agent-skills-build:/agent:/agent/repos}"
export PATH="/opt/mise/shims:/usr/local/bin:${PATH}"

# shellcheck source=apm-run.sh
source "${SCRIPT_DIR}/apm-run.sh"

if [[ ! -f "${ROOT}/apm.yml" ]]; then
  echo "skip apm install (no apm.yml): ${ROOT}"
  exit 0
fi

apm_install_with_sanitized_git "$@"
