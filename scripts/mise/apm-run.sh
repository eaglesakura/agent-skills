# shellcheck shell=bash
# apm 0.30 以降は、認証情報を含む url.*.insteadOf があると
# github.com 上の依存取得を拒否する。
# Cloud Agent はその rewrite を ~/.gitconfig に書く。
# apm プロセスにだけ、その節を外した gitconfig を渡す。
# 認証そのものは gh / GITHUB_TOKEN / git credential に残す。
#
# git config --file --includes --null --list で include / includeIf を展開し、
# 行頭空白や [URL] のような表記ゆれも git 自身に正規化させる。
# 展開後の include 行は残さない。残すと元ファイルの rewrite が再読込される。

write_apm_gitconfig_without_credential_urls() {
  local src="$1"
  local dst="$2"
  local entry key value

  : >"${dst}"
  chmod 600 "${dst}"
  if [[ ! -f "${src}" ]]; then
    return 0
  fi

  while IFS= read -r -d '' entry; do
    key="${entry%%$'\n'*}"
    value="${entry#*$'\n'}"

    # include 先の値は --includes で既に展開済み
    if [[ "${key}" =~ ^include(if\..+)?\.path$ ]]; then
      continue
    fi
    # credential 付き rewrite だけ落とす。user/pass を含まない insteadOf は残す
    if [[ "${key}" =~ ^url\.https?://[^/]*@ ]]; then
      continue
    fi

    git config --file "${dst}" --add "${key}" "${value}"
  done < <(git config --file "${src}" --includes --null --list)
}

apm_install_with_sanitized_git() {
  local src dst status=0
  src="${GIT_CONFIG_GLOBAL:-${HOME}/.gitconfig}"
  dst="$(mktemp)"
  chmod 600 "${dst}"
  # 呼び出し元の EXIT trap を潰さないよう RETURN で消す
  trap 'rm -f "${dst}"' RETURN

  write_apm_gitconfig_without_credential_urls "${src}" "${dst}"

  if [[ -n "${MISE_PROJECT_DIR:-}" ]]; then
    GIT_CONFIG_GLOBAL="${dst}" mise -C "${MISE_PROJECT_DIR}" exec -- apm install "$@" || status=$?
  else
    GIT_CONFIG_GLOBAL="${dst}" mise exec -- apm install "$@" || status=$?
  fi
  trap - RETURN
  rm -f "${dst}"
  return "${status}"
}
