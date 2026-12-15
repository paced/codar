FROM debian:trixie-slim

ARG OPENCODE_VERSION=2.4.5

ENV DEBIAN_FRONTEND=noninteractive
ENV HOME=/home/codar
ENV PROTO_HOME=/home/codar/.proto
ENV GOPATH=/home/codar/.go
ENV XDG_RUNTIME_DIR=/home/codar/.run
ENV PATH="/home/codar/.opencode/bin:${PROTO_HOME}/bin:${PROTO_HOME}/shims:/home/codar/.local/share/pnpm/bin:/home/codar/.local/bin:${GOPATH}/bin:/usr/local/bin:${PATH}"

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    caddy \
    cockpit \
    cockpit-podman \
    curl \
    fuse-overlayfs \
    git \
    gzip \
    jq \
    libcap2-bin \
    libstdc++6 \
    openssh-client \
    passt \
    passwd \
    podman \
    procps \
    ripgrep \
    slirp4netns \
    tar \
    uidmap \
    unzip \
    util-linux \
    xz-utils \
    zsh \
 && rm -rf /var/lib/apt/lists/*

RUN groupadd --gid 1000 codar \
 && useradd --uid 1000 --gid 1000 --create-home --home-dir /home/codar --shell /bin/bash codar \
 && { grep -q '^codar:' /etc/subuid 2>/dev/null || echo 'codar:100000:65536' >> /etc/subuid; } \
 && { grep -q '^codar:' /etc/subgid 2>/dev/null || echo 'codar:100000:65536' >> /etc/subgid; } \
 && install -d -o codar -g codar -m 700 /home/codar/.run \
 && install -d -o codar -g codar /home/codar/.local/bin \
 && install -d -o codar -g codar /home/codar/.local/state/codar \
 && install -d -o codar -g codar /home/codar/.config/opencode/skills \
 && setcap cap_net_bind_service=+ep /usr/bin/caddy

RUN curl -fsSL https://moonrepo.dev/install/proto.sh | bash -s -- --yes --no-modify-profile
RUN curl -fsSL https://opencode.ai/v2/install \
    | bash -s -- --version "${OPENCODE_VERSION}" --no-modify-path \
 && install -m755 /home/codar/.opencode/bin/opencode /usr/local/bin/opencode \
 && rm -rf /home/codar/.opencode

COPY skills/ /home/codar/.config/opencode/skills/
COPY scripts/install-software.sh /usr/local/bin/codar-install-software
COPY scripts/entrypoint.sh /usr/local/bin/codar-entrypoint

RUN chmod 755 /usr/local/bin/codar-install-software /usr/local/bin/codar-entrypoint \
 && chown -R codar:codar /home/codar

WORKDIR /home/codar

EXPOSE 4096 80 443 9090

ENTRYPOINT ["/usr/local/bin/codar-entrypoint"]

CMD ["opencode", "serve", "--hostname", "0.0.0.0", "--port", "4096"]
