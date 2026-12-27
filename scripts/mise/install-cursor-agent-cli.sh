#!/usr/bin/env bash
# Purpose:
#   skill-creator の description eval 向けに Cursor Agent CLI (`agent`) を固定版で入れる。
#   Claude Code (`claude`) は入れない。eval 実行は claude-alias-cursor の
#   trigger_opt_cursor.py が `agent` を呼ぶ前提である。
#
# Processing:
#   1. 公式配布の linux 向け tarball を HTTPS で取得する
#   2. 公開 SHA256 と、x64 ではリポジトリ固定ハッシュを照合する
#   3. ~/.local/share/cursor-agent へ展開し、~/.local/bin/agent を張る
#   4. 書き込み可能なら /usr/local/bin へも symlink する
#
# Example:
#   bash scripts/mise/install-cursor-agent-cli.sh
#
# Expected output:
#   `agent --version` が固定版を表示する。
set -euo pipefail

CURSOR_AGENT_VERSION="2026.12.23-045d656"
# linux/x64 の agent-cli-package.tar.gz。公式 install スクリプトと同じ配布物。
CURSOR_AGENT_SHA256_LINUX_X64="a3e30342107d18925ec8f0caaddfdaea187ea05b7d8498259c34e3bbb5635094"

OS="$(uname -s)"
case "${OS}" in
  Linux*) OS="linux" ;;
  *)
    echo "error: unsupported operating system: ${OS}" >&2
    exit 1
    ;;
esac

ARCH="$(uname -m)"
case "${ARCH}" in
  x86_64 | amd64) ARCH="x64" ;;
  arm64 | aarch64) ARCH="arm64" ;;
  *)
    echo "error: unsupported architecture: ${ARCH}" >&2
    exit 1
    ;;
esac

INSTALL_ROOT="${HOME}/.local/share/cursor-agent/versions"
FINAL_DIR="${INSTALL_ROOT}/${CURSOR_AGENT_VERSION}"
BIN_DIR="${HOME}/.local/bin"
AGENT_BIN="${FINAL_DIR}/cursor-agent"

already_installed=0
if [[ -x "${AGENT_BIN}" ]]; then
  installed_version="$("${AGENT_BIN}" --version 2>/dev/null || true)"
  if [[ "${installed_version}" == *"${CURSOR_AGENT_VERSION}"* ]]; then
    already_installed=1
  fi
fi

if [[ "${already_installed}" -eq 0 ]]; then
  mkdir -p "${INSTALL_ROOT}" "${BIN_DIR}"
  temp_work_dir="$(mktemp -d "${INSTALL_ROOT}/.tmp-${CURSOR_AGENT_VERSION}-XXXXXX")"
  cleanup() {
    rm -rf "${temp_work_dir}"
  }
  trap cleanup EXIT

  download_url="https://downloads.cursor.com/lab/${CURSOR_AGENT_VERSION}/${OS}/${ARCH}/agent-cli-package.tar.gz"
  sha256_url="${download_url}.sha256"
  temp_archive="${temp_work_dir}/agent-cli-package.tar.gz"
  temp_sha256="${temp_work_dir}/agent-cli-package.tar.gz.sha256"
  temp_extract_dir="${temp_work_dir}/extract"
  mkdir -p "${temp_extract_dir}"

  curl -fsSL --proto '=https' --proto-redir '=https' --max-redirs 0 "${sha256_url}" -o "${temp_sha256}"
  curl -fSL --proto '=https' --proto-redir '=https' --max-redirs 0 "${download_url}" -o "${temp_archive}"

  expected_sha256="$(awk '
    { sub(/\r$/, "") }
    /^[[:space:]]*$/ { next }
    {
      if (++lines > 1) { bad = 1; exit }
      line = $0
      sub(/^[[:space:]]+/, "", line)
      sub(/[[:space:]]+$/, "", line)
      digest = tolower(substr(line, 1, 64))
      if (length(digest) != 64 || digest ~ /[^0-9a-f]/) { bad = 1; exit }
      rest = substr(line, 65)
      if (rest != "") {
        if (rest !~ /^[ \t]+/) { bad = 1; exit }
        sub(/^[ \t]+\*?/, "", rest)
        if (rest != "agent-cli-package.tar.gz") { bad = 1; exit }
      }
    }
    END { if (!bad && lines == 1) print digest }
  ' "${temp_sha256}")"

  if [[ -z "${expected_sha256}" ]]; then
    echo "error: invalid published checksum for Cursor Agent CLI" >&2
    exit 1
  fi

  if [[ "${ARCH}" == "x64" && "${expected_sha256}" != "${CURSOR_AGENT_SHA256_LINUX_X64}" ]]; then
    echo "error: published checksum ${expected_sha256} does not match pinned ${CURSOR_AGENT_SHA256_LINUX_X64}" >&2
    exit 1
  fi

  actual_sha256="$(sha256sum "${temp_archive}" | awk '{print tolower($1)}')"
  if [[ "${actual_sha256}" != "${expected_sha256}" ]]; then
    echo "error: checksum mismatch for agent-cli-package.tar.gz (expected ${expected_sha256}, got ${actual_sha256})" >&2
    exit 1
  fi

  tar --strip-components=1 -xzf "${temp_archive}" -C "${temp_extract_dir}"
  rm -rf "${FINAL_DIR}"
  mv "${temp_extract_dir}" "${FINAL_DIR}"
  trap - EXIT
  rm -rf "${temp_work_dir}"
fi

if [[ ! -x "${AGENT_BIN}" ]]; then
  echo "error: Cursor Agent CLI binary is missing: ${AGENT_BIN}" >&2
  exit 1
fi

mkdir -p "${BIN_DIR}"
ln -sfn "${AGENT_BIN}" "${BIN_DIR}/agent"
ln -sfn "${AGENT_BIN}" "${BIN_DIR}/cursor-agent"

link_system_bin() {
  local dest_dir="$1"
  if [[ -d "${dest_dir}" && -w "${dest_dir}" ]]; then
    ln -sfn "${AGENT_BIN}" "${dest_dir}/agent"
    ln -sfn "${AGENT_BIN}" "${dest_dir}/cursor-agent"
  fi
}

link_system_bin /usr/local/bin

export PATH="${BIN_DIR}:/usr/local/bin:${PATH}"
echo "Cursor Agent CLI $(agent --version)"
