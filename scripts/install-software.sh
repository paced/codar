#!/usr/bin/env bash
set -euo pipefail

export HOME="${HOME:-/home/codar}"
export PROTO_HOME="${PROTO_HOME:-$HOME/.proto}"
export PROTO_CONFIG_MODE="${PROTO_CONFIG_MODE:-global}"
export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
export GOPATH="${GOPATH:-$HOME/.go}"
export PATH="$HOME/.opencode/bin:$PROTO_HOME/shims:$PROTO_HOME/bin"\
":$PNPM_HOME/bin:$HOME/.local/bin:$HOME/.bin"\
":$GOPATH/bin:/usr/local/bin:$PATH"

software_dir="${CODAR_SOFTWARE_DIR:-$HOME/.config/shell/software}"
mode="${1:-all}"

log() { printf 'codar: %s\n' "$*" >&2; }
warn() { printf 'codar: warning: %s\n' "$*" >&2; }

case "$mode" in
    all | --apt-only | --user-only) ;;
    *)
        printf 'usage: codar-install-software [--apt-only | --user-only]\n' >&2
        exit 2
        ;;
esac

if [ "$mode" != "--apt-only" ] && command -v proto >/dev/null 2>&1 && [ -f "$PROTO_HOME/.prototools" ]; then
    log "installing proto toolchains from $PROTO_HOME/.prototools"
    if ! (cd "$HOME" && proto install --config-mode global --yes); then
        warn "proto install failed; continuing"
    fi
fi

if [ ! -d "$software_dir" ]; then
    log "no software directory at $software_dir; skipping dependency install"
    exit 0
fi

entries() {
    local file="$1" line
    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        line="${line%%#*}"
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [ -n "$line" ] || continue
        printf '%s\n' "$line"
    done <"$file"
}

tool_name() {
    local manager="$1" entry="$2" path
    case "$manager" in
        go | uv-tool)
            path="${entry%@*}"
            printf '%s\n' "${path##*/}"
            ;;
        pnpm)
            case "$entry" in
                @biomejs/biome) printf 'biome\n' ;;
                @typescript/native-preview) printf 'tsgo\n' ;;
                @playwright/cli) printf 'playwright-cli\n' ;;
                *)
                    path="${entry%@*}"
                    printf '%s\n' "${path##*/}"
                    ;;
            esac
            ;;
        *)
            printf '%s\n' "$entry"
            ;;
    esac
}

run_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        warn "cannot run $*: needs root or sudo"
        return 1
    fi
}

software_dirs=("$software_dir/common")
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release 2>/dev/null || true
    case " ${ID:-} ${ID_LIKE:-} " in
        *debian* | *ubuntu*) software_dirs+=("$software_dir/debian") ;;
    esac
fi

if [ "$mode" != "--user-only" ]; then
    missing_apt=()
    for dir in "${software_dirs[@]}"; do
        file="$dir/apt-install.txt"
        [ -f "$file" ] || continue
        while IFS= read -r entry; do
            [ -n "$entry" ] || continue
            if command -v dpkg-query >/dev/null 2>&1 &&
                dpkg-query -W -f='${Status}\n' "$entry" 2>/dev/null | grep -q '^install ok installed$'; then
                continue
            fi
            missing_apt+=("$entry")
        done < <(entries "$file")
    done

    if [ "${#missing_apt[@]}" -gt 0 ]; then
        log "installing apt packages: ${missing_apt[*]}"
        if run_root env DEBIAN_FRONTEND=noninteractive apt-get update &&
            run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing_apt[@]}"; then
            :
        else
            warn "apt install failed for: ${missing_apt[*]}"
        fi
    fi
fi

if [ "$mode" != "--apt-only" ]; then
    for dir in "${software_dirs[@]}"; do
        [ -d "$dir" ] || continue
        for file in "$dir"/*-install.txt; do
            [ -f "$file" ] || continue
            base="${file##*/}"
            manager="${base%-install.txt}"
            case "$manager" in
                apt | proto | brew) continue ;;
            esac

            while IFS= read -r entry; do
                [ -n "$entry" ] || continue
                tool="$(tool_name "$manager" "$entry")"
                if command -v "$tool" >/dev/null 2>&1; then
                    continue
                fi
                log "installing $tool ($manager: $entry)"
                case "$manager" in
                    go)
                        target="$entry"
                        case "$target" in
                            *@*) ;;
                            *) target="${target}@latest" ;;
                        esac
                        if ! command -v go >/dev/null 2>&1; then
                            warn "go is unavailable; skipping $entry"
                            break
                        fi
                        if ! go install "$target"; then
                            warn "failed to install $entry"
                        fi
                        ;;
                    pnpm)
                        if ! command -v pnpm >/dev/null 2>&1; then
                            warn "pnpm is unavailable; skipping $entry"
                            break
                        fi
                        if ! pnpm add -g "$entry"; then
                            warn "failed to install $entry"
                        fi
                        ;;
                    uv-tool)
                        if ! command -v uv >/dev/null 2>&1; then
                            warn "uv is unavailable; skipping $entry"
                            break
                        fi
                        if ! uv tool install "$entry"; then
                            warn "failed to install $entry"
                        fi
                        ;;
                    *)
                        warn "unknown installer '$manager' for $entry"
                        ;;
                esac
            done < <(entries "$file")
        done
    done
fi
