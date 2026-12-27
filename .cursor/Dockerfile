# Grok Build Cloud Agent 用ベースイメージ（Ubuntu 26.04 + mise + apm）
#
# ツールのピンはリポジトリ直下の .mise.toml が正とする（ビルド時に COPY して mise install）。
# mise 本体は tar 展開を避け、linux-x64 の生バイナリを SHA256 検証して入れる。
# QEMU 上の GNU tar によるリリース展開失敗を避けるため。

ARG UBUNTU_VERSION=26.04
FROM ubuntu:${UBUNTU_VERSION}

ARG DEBIAN_FRONTEND=noninteractive

# mise 本体。更新時は SHASUMS256.txt の linux-x64 生バイナリ値も合わせて更新する。
ARG MISE_VERSION=v2026.12.19
ARG MISE_SHA256=0ac81ba56d0b4fbe8830b1baf795ff40f98cde7ee930433d6b377f94dabad238

ENV LANG=C.UTF-8 \
    MISE_YES=1 \
    MISE_DATA_DIR=/opt/mise \
    MISE_CONFIG_DIR=/opt/mise \
    MISE_CACHE_DIR=/opt/mise/cache \
    MISE_TRUSTED_CONFIG_PATHS=/workspace:/opt/agent-skills-build:/agent:/agent/repos \
    CURSOR_AGENT_BIN=agent \
    PATH=/opt/mise/shims:/home/ubuntu/.local/bin:/usr/local/bin:${PATH}

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    gzip \
    libatomic1 \
    sudo \
    tar \
    unzip \
    xz-utils \
    zip \
    tmux \
  && rm -rf /var/lib/apt/lists/*

# Cloud Agent は ubuntu ユーザで動作する。
# ubuntu 公式イメージは既に ubuntu ユーザを持つため、useradd は必要なときだけ行い、
# NOPASSWD は常に書く。
RUN if ! id ubuntu >/dev/null 2>&1; then \
      useradd -m -s /bin/bash ubuntu; \
    fi \
  && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ubuntu \
  && chmod 0440 /etc/sudoers.d/ubuntu

# /root 配下へ入れると USER ubuntu から Permission denied になるため
# /usr/local/bin へ直接インストールする。tar.gz は使わない。
RUN set -eu; \
  curl -fsSL "https://github.com/jdx/mise/releases/download/${MISE_VERSION}/mise-${MISE_VERSION}-linux-x64" \
    -o /tmp/mise; \
  echo "${MISE_SHA256}  /tmp/mise" | sha256sum -c -; \
  install -m 755 /tmp/mise /usr/local/bin/mise; \
  rm -f /tmp/mise; \
  mise --version

RUN mkdir -p /opt/mise /opt/agent-skills-build \
  && chown -R ubuntu:ubuntu /opt/mise /opt/agent-skills-build

RUN printf '%s\n' \
  'export MISE_DATA_DIR=/opt/mise' \
  'export MISE_CONFIG_DIR=/opt/mise' \
  'export MISE_CACHE_DIR=/opt/mise/cache' \
  'export MISE_TRUSTED_CONFIG_PATHS=/workspace:/opt/agent-skills-build:/agent:/agent/repos' \
  'export CURSOR_AGENT_BIN=agent' \
  'export PATH="/opt/mise/shims:/home/ubuntu/.local/bin:/usr/local/bin:${PATH}"' \
  > /etc/profile.d/mise.sh \
  && chmod 644 /etc/profile.d/mise.sh

USER ubuntu
WORKDIR /opt/agent-skills-build

COPY --chown=ubuntu:ubuntu .mise.toml ./.mise.toml
COPY --chown=ubuntu:ubuntu scripts/mise/python-requirements.txt scripts/mise/python-packages-install.sh scripts/mise/install-cursor-agent-cli.sh ./scripts/mise/

RUN mise trust \
  && mise install \
  && mise reshim \
  && apm --version \
  && node --version \
  && npx --version \
  && python --version \
  && python3 --version \
  && markdownlint-cli2 --version \
  && bash ./scripts/mise/python-packages-install.sh \
  && python3 -c "import yaml; print(yaml.__version__)" \
  && bash ./scripts/mise/install-cursor-agent-cli.sh

# ubuntu では /usr/local/bin に書けないため、login PATH 用に root で symlink する。
USER root
RUN ln -sfn /home/ubuntu/.local/bin/agent /usr/local/bin/agent \
  && ln -sfn /home/ubuntu/.local/bin/cursor-agent /usr/local/bin/cursor-agent \
  && agent --version \
  && agent --help >/dev/null
USER ubuntu

WORKDIR /workspace
