#!/usr/bin/env bash
# Purpose:
#   packages/*/apm.yml をすべてローカル path 依存として一時プロジェクトへ
#   apm install し、packages/ の SKILL が再現可能に入ることを確認する。
#   リポジトリ本体の apm.yml は変更しない。
#
# Example:
#   bash scripts/mise/packages-install.sh
#   mise run packages:install
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

if [[ -n "${CURSOR_WORKSPACE:-}" && -d "${CURSOR_WORKSPACE}" ]]; then
  ROOT="${CURSOR_WORKSPACE}"
elif [[ -d "${PWD}/packages" ]]; then
  ROOT="${PWD}"
fi

export MISE_DATA_DIR="${MISE_DATA_DIR:-/opt/mise}"
export MISE_CONFIG_DIR="${MISE_CONFIG_DIR:-/opt/mise}"
export MISE_CACHE_DIR="${MISE_CACHE_DIR:-/opt/mise/cache}"
export MISE_TRUSTED_CONFIG_PATHS="${MISE_TRUSTED_CONFIG_PATHS:-/workspace:${ROOT}:/opt/agent-skills-build:/agent:/agent/repos}"
export PATH="/opt/mise/shims:/usr/local/bin:${PATH}"
# mise -C は cwd も変えるため使わない。一時プロジェクト側でツールを解決する。
unset MISE_PROJECT_DIR

# shellcheck source=apm-run.sh
source "${SCRIPT_DIR}/apm-run.sh"

workdir="$(mktemp -d)"
trap 'rm -rf "${workdir}"' EXIT

manifest="${workdir}/apm.yml"
{
  cat <<'EOF'
name: eaglesakura/agent-skills-packages
version: 0.1.0
targets:
  - cursor
dependencies:
  apm:
EOF
  found=0
  package_names=()
  for package_manifest in "${ROOT}"/packages/*/apm.yml; do
    [[ -f "${package_manifest}" ]] || continue
    package_dir="$(cd "$(dirname "${package_manifest}")" && pwd)"
    package_names+=("$(basename "${package_dir}")")
    # YAML 単一引用符。path 内の ' は '' にエスケープする
    printf "    - path: '%s'\n" "${package_dir//\'/\'\'}"
    found=$((found + 1))
  done
  if [[ "${found}" -eq 0 ]]; then
    echo "error: no packages/*/apm.yml found under ${ROOT}" >&2
    exit 1
  fi
} >"${manifest}"

# 一時ディレクトリでも mise が apm を解決できるよう、ルートの .mise.toml を置く
cp "${ROOT}/.mise.toml" "${workdir}/.mise.toml"

echo "packages install manifest: ${manifest}"
cat "${manifest}"

cd "${workdir}"
mise trust
apm_install_with_sanitized_git "$@"

missing=0
for package_name in "${package_names[@]}"; do
  if [[ ! -d "${workdir}/apm_modules/_local/${package_name}" ]]; then
    echo "error: package was not installed: ${package_name}" >&2
    missing=1
  fi
done
if [[ "${missing}" -ne 0 ]]; then
  exit 1
fi

skill_count="$(find "${workdir}/.agents/skills" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')"
if [[ "${skill_count}" -eq 0 ]]; then
  echo "error: packages install produced no skills under ${workdir}/.agents/skills" >&2
  exit 1
fi

echo "packages install ok: ${found} packages, ${skill_count} skill directories"
