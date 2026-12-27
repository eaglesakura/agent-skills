#!/usr/bin/env bash
# Purpose:
#   Grok Build Cloud の install フェーズで mise ツールを揃え、
#   apm.yml があるときだけ APM 依存を展開する。
#
# Processing:
#   1. ワークスペースへ移動し mise の PATH / データディレクトリを設定する
#   2. mise trust / mise install で .mise.toml のツールを揃える
#   3. apm.yml がある場合だけ mise run apm:install を実行する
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
export PATH="/opt/mise/shims:/usr/local/bin:${PATH}"

if [[ -f "${ROOT}/.mise.toml" ]]; then
  mise trust
  mise install
  mise reshim
else
  echo "skip mise install (no .mise.toml): ${ROOT}"
fi

if [[ -f "${ROOT}/apm.yml" ]]; then
  echo "apm install: ${ROOT}"
  mise run apm:install
else
  echo "skip apm install (no apm.yml): ${ROOT}"
fi
