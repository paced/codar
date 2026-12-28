FROM debian:trixie-slim AS base

ARG OPENCODE_VERSION=2.6.7

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    HOME=/home/codar \
    PROTO_HOME=/home/codar/.proto \
    PROTO_CONFIG_MODE=global \
    PNPM_HOME=/home/codar/.local/share/pnpm \
    GOPATH=/home/codar/.go \
    XDG_RUNTIME_DIR=/home/codar/.run

ENV PATH="/home/codar/.opencode/bin:${PROTO_HOME}/shims:${PROTO_HOME}/bin"
ENV PATH="${PATH}:/home/codar/.local/share/pnpm/bin:/home/codar/.local/bin"
ENV PATH="${PATH}:/home/codar/.bin:${GOPATH}/bin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# Debian backports ships openssh 10.6p2, which supports post-quantum SSH keys.

RUN echo "deb http://deb.debian.org/debian trixie-backports main" > /etc/apt/sources.list.d/backports.list

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update \
    && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    caddy \
    cockpit \
    cockpit-podman \
    cron \
    curl \
    fuse-overlayfs \
    git \
    gzip \
    jq \
    libcap2-bin \
    libstdc++6 \
    locales \
    passt \
    passwd \
    podman \
    procps \
    ripgrep \
    slirp4netns \
    tar \
    uidmap \
    unattended-upgrades \
    unzip \
    util-linux \
    xz-utils \
    zsh \
    && apt-get install -y --no-install-recommends -t trixie-backports \
    openssh-server \
    openssh-client

RUN sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' \
    > /etc/apt/apt.conf.d/20auto-upgrades \
    && mkdir -p /etc/ssh/sshd_config.d \
    && cat > /etc/ssh/sshd_config.d/10-codar.conf <<'EOF'
Port 5022
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitEmptyPasswords no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
AllowUsers codar
X11Forwarding no
PrintMotd no
EOF
RUN ssh-keygen -A \
    && { [ -e /usr/bin/bat ] || ln -s batcat /usr/bin/bat; }

# slirp4netns works reliably for rootless port publishing inside the container namespace; pasta
# cannot open the network namespace from the nested user namespace on some hosts.

RUN mkdir -p /etc/containers \
    && cat > /etc/containers/containers.conf <<'EOF'
[network]
default_rootless_network_cmd = "slirp4netns"
EOF

RUN groupadd --gid 1000 codar \
    && useradd --uid 1000 --gid 1000 --create-home --home-dir /home/codar --shell /bin/zsh codar \
    && { grep -q '^codar:' /etc/subuid 2>/dev/null || echo 'codar:100000:65536' >> /etc/subuid; } \
    && { grep -q '^codar:' /etc/subgid 2>/dev/null || echo 'codar:100000:65536' >> /etc/subgid; } \
    && install -d -o codar -g codar -m 700 /home/codar/.run \
    && install -d -o codar -g codar -m 700 /home/codar/.ssh \
    && install -d -o codar -g codar /home/codar/.local/bin \
    && install -d -o codar -g codar /home/codar/.local/state/codar \
    && install -d -o codar -g codar /home/codar/.local/share/pnpm/store \
    && install -d -o codar -g codar /home/codar/.cache/uv \
    && install -d -o codar -g codar /home/codar/.go/pkg/mod \
    && install -d -o codar -g codar /home/codar/.config/opencode/skills \
    && install -d -o codar -g codar /home/codar/.config/shell \
    && install -d -o codar -g codar /home/codar/.config/caddy \
    && install -d -o codar -g codar /home/codar/.local/share/caddy \
    && install -d -o codar -g codar /home/codar/deployments \
    && install -d -o codar -g codar /home/codar/projects \
    && install -d /usr/local/share/codar \
    && echo 'PROTO_CONFIG_MODE=global' >> /etc/environment \
    && touch /usr/local/share/codar/root-ca.crt \
    && touch /home/codar/.dotconfig.yaml /home/codar/.ssh/authorized_keys \
    && chown codar:codar /home/codar/.dotconfig.yaml /home/codar/.ssh/authorized_keys \
    && chmod 600 /home/codar/.ssh/authorized_keys \
    && setcap cap_net_bind_service=+ep /usr/bin/caddy

# Install scripts are downloaded to files rather than piped into bash so a failed fetch reports the
# curl error instead of being masked by the pipe, and retried since the CDNs intermittently 503.

RUN curl -fsSL --retry 5 --retry-all-errors --retry-delay 3 \
    https://moonrepo.dev/install/proto.sh -o /tmp/proto.sh \
    && bash /tmp/proto.sh --yes --no-modify-profile \
    && rm /tmp/proto.sh
RUN curl -fsSL --retry 5 --retry-all-errors --retry-delay 3 \
    https://opencode.ai/v2/install -o /tmp/opencode-install.sh \
    && for attempt in 1 2 3; do \
    if bash /tmp/opencode-install.sh --version "${OPENCODE_VERSION}" --no-modify-path; then break; fi; \
    if [ "${attempt}" = 3 ]; then exit 1; fi; \
    sleep 5; \
    done \
    && rm /tmp/opencode-install.sh

# Prezto and the base dotfiles are installed here; the entrypoint links them and clones any bespoke
# repositories configured by the mounted .dotconfig.yaml for the generic runtime image.

RUN git clone --depth 1 --recurse-submodules --shallow-submodules \
    https://github.com/sorin-ionescu/prezto.git /home/codar/.zprezto \
    && git clone https://github.com/paced/dotfiles.git /home/codar/.dotfiles

COPY scripts/install-software.sh /usr/local/bin/codar-install-software
COPY scripts/profile-merge-software.sh /usr/local/bin/codar-merge-software
COPY scripts/entrypoint.sh /usr/local/bin/codar-entrypoint
COPY skills/codar /home/codar/.config/opencode/skills/codar

RUN chmod 755 /usr/local/bin/codar-install-software \
    /usr/local/bin/codar-merge-software \
    /usr/local/bin/codar-entrypoint \
    && chown -R codar:codar /home/codar

WORKDIR /home/codar

EXPOSE 4096 5022 80 443

ENTRYPOINT ["/usr/local/bin/codar-entrypoint"]

CMD ["opencode", "serve", "--hostname", "0.0.0.0", "--port", "4096"]

FROM base AS profile-tools

ARG PROFILE=unknown

COPY --from=profile-tools-input --chown=codar:codar / /tmp/profile-tools/

RUN setpriv --reuid=1000 --regid=1000 --clear-groups \
    env HOME=/home/codar USER=codar LOGNAME=codar \
    /usr/local/bin/codar-merge-software /tmp/profile-tools \
    && rm -rf /tmp/profile-tools

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    /usr/local/bin/codar-install-software --apt-only

RUN --mount=type=cache,target=/home/codar/.proto/cache,uid=1000,gid=1000 \
    --mount=type=cache,target=/home/codar/.go/pkg/mod,uid=1000,gid=1000 \
    --mount=type=cache,target=/home/codar/.cache/go-build,uid=1000,gid=1000 \
    --mount=type=cache,target=/home/codar/.cache/uv,uid=1000,gid=1000 \
    setpriv --reuid=1000 --regid=1000 --clear-groups \
    env HOME=/home/codar USER=codar LOGNAME=codar \
    UV_LINK_MODE=copy \
    npm_config_package_import_method=copy \
    /usr/local/bin/codar-install-software --user-only \
    && rm -rf /home/codar/.proto/temp

FROM profile-tools AS profile-config

ARG PROFILE=unknown
ARG PROFILE_REVISION=unknown

COPY --from=profile-config-input --chown=codar:codar / /tmp/profile-config/

RUN install -o codar -g codar -m 644 \
    /tmp/profile-config/.dotconfig.yaml /home/codar/.dotfiles/.dotconfig.yaml \
    && rm -rf /home/codar/dotfiles-repos \
    && install -d -o codar -g codar /home/codar/dotfiles-repos \
    && if [ -d /tmp/profile-config/repos ]; then \
    cp -a /tmp/profile-config/repos/. /home/codar/dotfiles-repos/; \
    fi \
    && chown -R codar:codar /home/codar/dotfiles-repos \
    && rm -rf /tmp/profile-config \
    && setpriv --reuid=1000 --regid=1000 --clear-groups \
    env HOME=/home/codar USER=codar LOGNAME=codar \
    GIT_TERMINAL_PROMPT=0 \
    GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5" \
    /home/codar/.dotfiles/meta/scripts/link.sh \
    && find /home/codar \
    \( -path /home/codar/.dotfiles -o -path /home/codar/dotfiles-repos \) -prune \
    -o \( -name '*.bak' -o -name '*.bak.*' \) -exec rm -f -- {} + \
    && install -d -o codar -g codar /home/codar/.local/state/dotfiles \
    && date +%s > /home/codar/.local/state/dotfiles/last-upgrade.Linux \
    && chown codar:codar /home/codar/.local/state/dotfiles/last-upgrade.Linux \
    && printf 'profile=%s\nrevision=%s\nuid=%s\ngid=%s\n' \
    "$PROFILE" "$PROFILE_REVISION" "$(id -u codar)" "$(id -g codar)" \
    > /usr/local/share/codar/baked

LABEL org.paced.codar.profile="${PROFILE}" \
    org.paced.codar.revision="${PROFILE_REVISION}"

FROM base AS runtime

LABEL org.paced.codar.variant="runtime"
