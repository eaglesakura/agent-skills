#!/usr/bin/env bash
# Purpose:
#   Grok Build Cloud の install フェーズで mise ツールを揃え、
#   apm.yml があるときだけ APM 依存を展開する。
#
# Processing:
#   1. ワークスペースへ移動し mise の PATH / データディレクトリを設定する
#   2. mise trust / mise install で .mise.toml のツールを揃える
#   3. python-packages-install.sh があるとき、mise Python へ固定パッケージを入れる
#   4. apm.yml がある場合だけ apm install する。task が無ければ同ディレクトリの
#      apm-install.sh にフォールバックする
#
# Example:
#   bash scripts/mise/cloud-agent-install.sh
#
# Expected output:
#   mise がツールをインストールする。
#   apm.yml が無いリポジトリでは apm install をスキップして成功する。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# この環境を他リポジトリへ流用したときも、実行中ワークスペースを優先する。
if [[ -n "${CURSOR_WORKSPACE:-}" && -d "${CURSOR_WORKSPACE}" ]]; then
  ROOT="${CURSOR_WORKSPACE}"
elif [[ -f "${PWD}/.mise.toml" || -f "${PWD}/apm.yml" ]]; then
  ROOT="${PWD}"
fi

cd "${ROOT}"

export MISE_DATA_DIR="${MISE_DATA_DIR:-/opt/mise}"
export MISE_CONFIG_DIR="${MISE_CONFIG_DIR:-/opt/mise}"
export MISE_CACHE_DIR="${MISE_CACHE_DIR:-/opt/mise/cache}"
export MISE_TRUSTED_CONFIG_PATHS="${MISE_TRUSTED_CONFIG_PATHS:-/workspace:${ROOT}:/opt/agent-skills-build:/agent:/agent/repos}"
export PATH="/opt/mise/shims:${HOME}/.local/bin:/usr/local/bin:${PATH}"
export CURSOR_AGENT_BIN="${CURSOR_AGENT_BIN:-agent}"

if [[ -f "${ROOT}/.mise.toml" ]]; then
  mise trust
  mise install
  mise reshim
else
  echo "skip mise install (no .mise.toml): ${ROOT}"
fi

if [[ -f "${SCRIPT_DIR}/python-packages-install.sh" ]]; then
  bash "${SCRIPT_DIR}/python-packages-install.sh"
fi

if [[ -f "${ROOT}/apm.yml" ]]; then
  echo "apm install: ${ROOT}"
  if [[ -f "${ROOT}/.mise.toml" ]] && mise task ls 2>/dev/null | grep -qE '(^|[[:space:]])apm:install($|[[:space:]])'; then
    mise run apm:install
  elif [[ -f "${SCRIPT_DIR}/apm-install.sh" ]]; then
    bash "${SCRIPT_DIR}/apm-install.sh"
  else
    echo "error: apm.yml exists but neither apm:install task nor apm-install.sh is available" >&2
    exit 1
  fi
else
  echo "skip apm install (no apm.yml): ${ROOT}"
fi
