#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/home/codar}"
export PROTO_HOME="${PROTO_HOME:-$HOME/.proto}"
export PROTO_CONFIG_MODE="${PROTO_CONFIG_MODE:-global}"
export GOPATH="${GOPATH:-$HOME/.go}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$HOME/.run}"
export PATH="$HOME/.opencode/bin:$PROTO_HOME/shims:$PROTO_HOME/bin"
export PATH="$PATH:$HOME/.local/share/pnpm/bin:$HOME/.local/bin"
export PATH="$PATH:$HOME/.bin:$GOPATH/bin"
export PATH="$PATH:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

puid="${PUID:-1000}"
pgid="${PGID:-1000}"
state_dir="$HOME/.local/state/codar"
profile_marker=/usr/local/share/codar/baked

log() { printf 'codar: %s\n' "$*" >&2; }
warn() { printf 'codar: warning: %s\n' "$*" >&2; }

baked=0
baked_uid=
baked_gid=
if [ -r "$profile_marker" ]; then
    baked=1
    baked_uid="$(sed -n 's/^uid=//p' "$profile_marker" | head -n 1)"
    baked_gid="$(sed -n 's/^gid=//p' "$profile_marker" | head -n 1)"
fi

baked_matches=0
if [ "$baked" -eq 1 ] && [ "$baked_uid" = "$puid" ] && [ "$baked_gid" = "$pgid" ]; then
    baked_matches=1
fi

# Recursively chown a directory to PUID/PGID, skipping rootless Podman storage.
#
# Podman storage contains files owned by subordinate UIDs; chowning it would break container state.
chown_recursive() {
    local dir="$1"
    [ -d "$dir" ] || return 0
    find "$dir" \
        \( -path "$HOME/.local/share/containers" -o -path "$HOME/.cache/containers" \) -prune -o \
        -exec chown "$puid:$pgid" {} + 2>/dev/null || true
}

if [ "$(id -u)" -ne 0 ]; then
    warn "entrypoint is not running as root; skipping privilege drop"
    exec "$@"
fi

if ! id -u codar >/dev/null 2>&1; then
    groupadd --gid "$pgid" codar || warn "failed to create codar group"
    useradd --uid "$puid" --gid "$pgid" --home-dir "$HOME" --shell /bin/zsh codar \
        || warn "failed to create codar user"
else
    if [ "$(id -g codar)" != "$pgid" ]; then
        groupmod -g "$pgid" codar || warn "failed to change codar gid to $pgid"
    fi
    if [ "$(id -u codar)" != "$puid" ]; then
        usermod -u "$puid" -g "$pgid" codar || warn "failed to change codar uid to $puid"
    fi
fi

mkdir -p "$state_dir" "$HOME/.local/bin" "$HOME/.local/share" \
    "$HOME/.local/share/caddy" "$HOME/.local/share/containers" "$HOME/deployments" \
    "$HOME/projects" "$HOME/.cache" "$HOME/.config" "$HOME/.config/caddy" "$HOME/.ssh" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR" "$HOME/.ssh"
chmod 600 "$HOME/.ssh/authorized_keys" 2>/dev/null || true

# Trust the mounted root CA (if it is non-empty) for tools that make outbound HTTPS requests.

root_ca=/usr/local/share/codar/root-ca.crt
if [ -s "$root_ca" ]; then
    log "installing mounted root CA"
    cert_count="$(grep -c -- '-----BEGIN CERTIFICATE-----' "$root_ca" || true)"
    if [ "$cert_count" -gt 1 ]; then
        # A complete CA bundle (for example the host's ca-certificates.crt): replace the system
        # bundle with it so the container trusts exactly what the host trusts.

        install -m 644 "$root_ca" /etc/ssl/certs/ca-certificates.crt
    elif [ "$cert_count" -eq 1 ]; then
        rm -f /usr/local/share/ca-certificates/codar-root-ca-*.crt
        cp "$root_ca" /usr/local/share/ca-certificates/codar-root-ca.crt
        update-ca-certificates >/dev/null || warn "update-ca-certificates failed"
    else
        warn "mounted root CA does not contain any certificates"
    fi
fi

chown "$puid:$pgid" "$HOME" "$HOME/.local" "$HOME/.local/share" "$HOME/.local/bin" \
    "$HOME/.local/share/containers" "$HOME/deployments" "$HOME/projects" \
    "$HOME/.cache" "$HOME/.config" "$HOME/.config/caddy" "$state_dir" \
    "$HOME/.dotfiles" "$HOME/.zprezto" "$HOME/dotfiles-repos" "$XDG_RUNTIME_DIR" \
    2>/dev/null || true

if [ "$baked_matches" -eq 0 ]; then
    chown_recursive "$HOME/.local"
    chown_recursive "$HOME/.cache"
    chown -R "$puid:$pgid" \
        "$HOME/.proto" \
        "$HOME/.go" \
        "$HOME/.dotfiles" \
        "$HOME/.zprezto" \
        "$HOME/.config/shell" \
        "$HOME/.config/opencode" \
        "$HOME/.agents" \
        "$HOME/dotfiles-repos" \
        "$XDG_RUNTIME_DIR" \
        2>/dev/null || true
fi

as_user() {
    setpriv --reuid="$puid" --regid="$pgid" --clear-groups -- "$@"
}

export USER=codar
export LOGNAME=codar

update_dotfiles_repo() {
    local dir="$1"

    [ -d "$dir/.git" ] || return 0
    [ -w "$dir" ] || return 0

    if ! as_user env GIT_TERMINAL_PROMPT=0 \
        GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new" \
        git -C "$dir" fetch --prune origin >>"$state_dir/dotfiles.log" 2>&1; then
        return 0
    fi

    if as_user git -C "$dir" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
        as_user env GIT_TERMINAL_PROMPT=0 \
            GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new" \
            git -C "$dir" pull --ff-only >>"$state_dir/dotfiles.log" 2>&1 || true
    fi
}

if [ "$baked" -eq 0 ]; then
    # Feed the mounted .dotconfig.yaml to the base dotfiles and run its standard link step.

    if [ -s "$HOME/.dotconfig.yaml" ]; then
        cp --no-preserve=mode "$HOME/.dotconfig.yaml" "$HOME/.dotfiles/.dotconfig.yaml"
        chown "$puid:$pgid" "$HOME/.dotfiles/.dotconfig.yaml"
    elif [ -s "$HOME/.dotfiles/.dotconfig.yaml" ]; then
        chown "$puid:$pgid" "$HOME/.dotfiles/.dotconfig.yaml" 2>/dev/null || true
    fi

    if [ ! -d "$HOME/.dotfiles/.git" ]; then
        log "cloning dotfiles"
        as_user env GIT_TERMINAL_PROMPT=0 git clone https://github.com/paced/dotfiles.git "$HOME/.dotfiles" \
            >>"$state_dir/dotfiles.log" 2>&1 || warn "failed to clone dotfiles"
    else
        update_dotfiles_repo "$HOME/.dotfiles"
    fi

    for repo in "$HOME"/dotfiles-repos/*; do
        [ -d "$repo" ] || continue
        update_dotfiles_repo "$repo"
    done

    if [ -x "$HOME/.dotfiles/meta/scripts/link.sh" ]; then
        log "linking dotfiles"
        if ! as_user env \
            GIT_TERMINAL_PROMPT=0 \
            GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new" \
            timeout 120 "$HOME/.dotfiles/meta/scripts/link.sh" \
            >>"$state_dir/dotfiles.log" 2>&1; then
            warn "dotfiles link failed; see $state_dir/dotfiles.log"
        fi
    fi
fi

# Proto shims must precede bin for version detection, even after dotfiles' env.sh runs.

mkdir -p "$HOME/.config/shell"
if [ ! -e "$HOME/.config/shell/env.local.sh" ]; then
    cat >"$HOME/.config/shell/env.local.sh" <<'EOF'
# codar: keep Proto shims ahead of direct bins for runtime version detection.
export PROTO_CONFIG_MODE="${PROTO_CONFIG_MODE:-global}"
case ":$PATH:" in
    *":$PROTO_HOME/shims:$PROTO_HOME/bin:"*) ;;
    *)
        PATH="$(printf '%s' "$PATH" |
            awk -v RS=: -v ORS=: -v s="$PROTO_HOME/shims" -v b="$PROTO_HOME/bin" \
                '$0 != s && $0 != b && $0 != "" { print }')"
        PATH="$PROTO_HOME/shims:$PROTO_HOME/bin:${PATH%:}"
        export PATH
        ;;
esac
EOF
    chown "$puid:$pgid" "$HOME/.config/shell/env.local.sh"
fi

if [ "$baked" -eq 0 ] && [ -x /usr/local/bin/codar-install-software ]; then
    log "installing software"
    if ! /usr/local/bin/codar-install-software; then
        warn "dependency installation failed; continuing"
    fi
fi

if [ "$baked_matches" -eq 0 ]; then
    chown -R "$puid:$pgid" \
        "$HOME/.proto" \
        "$HOME/.go" \
        "$HOME/.bin" \
        2>/dev/null || true
    chown_recursive "$HOME/.local"
    chown_recursive "$HOME/.cache"
fi
chown "$puid:$pgid" "$HOME" "$HOME/deployments" "$HOME/.config" "$HOME/.config/caddy" \
    "$HOME/.config/shell" "$HOME/.config/shell/env.local.sh" "$state_dir" 2>/dev/null || true

# SSH server: port 5022, key-only, non-root logins only.

install -d -m 755 /run/sshd
ssh-keygen -A >/dev/null 2>&1 || true
if /usr/sbin/sshd -t >>"$state_dir/ssh.log" 2>&1; then
    /usr/sbin/sshd -D -e >>"$state_dir/ssh.log" 2>&1 &
else
    warn "sshd configuration is invalid; see $state_dir/ssh.log"
fi

if command -v cron >/dev/null 2>&1; then
    cron >>"$state_dir/cron.log" 2>&1 || warn "failed to start cron"
fi

if command -v podman >/dev/null 2>&1; then
    mkdir -p "$XDG_RUNTIME_DIR/podman"
    chown -R "$puid:$pgid" "$XDG_RUNTIME_DIR" 2>/dev/null || true
    as_user /bin/sh -c 'exec podman system service --time=0 "unix://$XDG_RUNTIME_DIR/podman/podman.sock" >"$HOME/.local/state/codar/podman.log" 2>&1' &

    (
        socket="$XDG_RUNTIME_DIR/podman/podman.sock"
        for _ in $(seq 1 50); do
            [ -S "$socket" ] && break
            sleep 0.1
        done
        if [ ! -S "$socket" ]; then
            warn "podman service socket did not become ready; deployment containers will not be started"
        fi
        containers="$(as_user podman ps --all --format '{{.Names}}' 2>>"$state_dir/podman.log" || true)"
        if [ -n "$containers" ]; then
            log "starting deployment containers"
            while IFS= read -r name; do
                [ -n "$name" ] || continue
                if ! as_user podman start "$name" >>"$state_dir/podman.log" 2>&1; then
                    warn "failed to start deployment container '$name'"
                fi
            done <<<"$containers"
        fi
    ) &
fi

if [ -x /usr/lib/cockpit/cockpit-ws ] && [ -x /usr/bin/cockpit-bridge ]; then
    as_user /bin/sh -c 'exec /usr/lib/cockpit/cockpit-ws --for-tls-proxy --address 127.0.0.1 --port 9090 --local-session /usr/bin/cockpit-bridge >"$HOME/.local/state/codar/cockpit.log" 2>&1' &
fi

if command -v caddy >/dev/null 2>&1; then
    if [ -z "${HOSTNAME:-}" ]; then
        warn "HOSTNAME must be set to configure Caddy"
    else
        caddyfile="$HOME/.config/caddy/Caddyfile"
        if [ ! -f "$caddyfile" ]; then
            cat >"$caddyfile" <<EOF
{
    admin 127.0.0.1:2019
    local_certs
}

codar.lan {
    reverse_proxy 127.0.0.1:9090
}

cockpit-podman-${HOSTNAME}.codar.lan {
    reverse_proxy 127.0.0.1:9090
}

*.codar.lan {
    respond "codar: no deployment for {http.request.host}" 404
}
EOF
            caddy fmt --overwrite "$caddyfile" >/dev/null 2>&1 || true
            chown "$puid:$pgid" "$HOME/.config/caddy" "$caddyfile" 2>/dev/null || true
        fi
        as_user /bin/sh -c 'exec caddy run --config "$HOME/.config/caddy/Caddyfile" --adapter caddyfile >"$HOME/.local/state/codar/caddy.log" 2>&1' &
    fi
fi

exec setpriv --reuid="$puid" --regid="$pgid" --clear-groups -- "$@"
