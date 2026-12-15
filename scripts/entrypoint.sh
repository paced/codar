#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/home/codar}"
export PROTO_HOME="${PROTO_HOME:-$HOME/.proto}"
export GOPATH="${GOPATH:-$HOME/.go}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$HOME/.run}"
export PATH="$HOME/.opencode/bin:$PROTO_HOME/bin:$PROTO_HOME/shims:$HOME/.local/share/pnpm/bin:$HOME/.local/bin:$GOPATH/bin:/usr/local/bin:$PATH"

puid="${PUID:-1000}"
pgid="${PGID:-1000}"

log() { printf 'codar: %s\n' "$*" >&2; }
warn() { printf 'codar: warning: %s\n' "$*" >&2; }

if [ "$(id -u)" -ne 0 ]; then
    warn "entrypoint is not running as root; skipping privilege drop"
    exec "$@"
fi

if ! id -u codar >/dev/null 2>&1; then
    groupadd --gid "$pgid" codar || warn "failed to create codar group"
    useradd --uid "$puid" --gid "$pgid" --home-dir "$HOME" --shell /bin/bash codar \
        || warn "failed to create codar user"
else
    if [ "$(id -g codar)" != "$pgid" ]; then
        groupmod -g "$pgid" codar || warn "failed to change codar gid to $pgid"
    fi
    if [ "$(id -u codar)" != "$puid" ]; then
        usermod -u "$puid" -g "$pgid" codar || warn "failed to change codar uid to $puid"
    fi
fi

mkdir -p "$HOME/.local/state/codar" "$HOME/.local/bin" "$HOME/.local/share" \
    "$HOME/.cache" "$HOME/.config" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

if [ -x /usr/local/bin/codar-install-software ]; then
    if ! /usr/local/bin/codar-install-software; then
        warn "dependency installation failed; continuing"
    fi
fi

chown "$puid:$pgid" "$HOME" "$HOME/.local" "$HOME/.cache" "$HOME/.config" 2>/dev/null || true
chown -R "$puid:$pgid" \
    "$HOME/.proto" \
    "$HOME/.go" \
    "$HOME/.local" \
    "$HOME/.cache" \
    "$XDG_RUNTIME_DIR" \
    2>/dev/null || true

as_user() {
    setpriv --reuid="$puid" --regid="$pgid" --clear-groups -- "$@"
}

export USER=codar
export LOGNAME=codar

if command -v podman >/dev/null 2>&1; then
    mkdir -p "$XDG_RUNTIME_DIR/podman"
    chown -R "$puid:$pgid" "$XDG_RUNTIME_DIR" 2>/dev/null || true
    as_user /bin/sh -c 'exec podman system service --time=0 "unix://$XDG_RUNTIME_DIR/podman/podman.sock" >"$HOME/.local/state/codar/podman.log" 2>&1' &
fi

if [ -x /usr/lib/cockpit/cockpit-ws ] && [ -x /usr/bin/cockpit-bridge ]; then
    as_user /bin/sh -c 'exec /usr/lib/cockpit/cockpit-ws --address 127.0.0.1 --port 9090 --local-session /usr/bin/cockpit-bridge >"$HOME/.local/state/codar/cockpit.log" 2>&1' &
fi

if command -v caddy >/dev/null 2>&1; then
    caddyfile="$HOME/.config/caddy/Caddyfile"
    if [ -n "${HOSTNAME:-}" ] && [ -n "${USERNAME:-}" ]; then
        if [ ! -f "$caddyfile" ]; then
            mkdir -p "$(dirname "$caddyfile")"
            domain="${HOSTNAME}-${USERNAME:0:4}.dev.lan"
            cat >"$caddyfile" <<EOF
{
    admin off
}

cockpit-podman-${domain} {
    tls internal
    reverse_proxy 127.0.0.1:9090
}
EOF
            chown "$puid:$pgid" "$(dirname "$caddyfile")" "$caddyfile" 2>/dev/null || true
        fi
        as_user /bin/sh -c 'exec caddy run --config "$HOME/.config/caddy/Caddyfile" --adapter caddyfile >"$HOME/.local/state/codar/caddy.log" 2>&1' &
    else
        warn "HOSTNAME and USERNAME must be set to configure Caddy"
    fi
fi

exec setpriv --reuid="$puid" --regid="$pgid" --clear-groups -- "$@"
