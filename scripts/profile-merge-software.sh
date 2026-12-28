#!/usr/bin/env bash
set -euo pipefail

profile_dir="${1:?usage: codar-merge-software <profile-dir>}"
dotconfig="$profile_dir/.dotconfig.yaml"
base_dotfiles="${BASE_DOTFILES:-$HOME/.dotfiles}"

trim() {
    local value="$1"

    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    printf '%s' "$value"
}

unquote() {
    local value="$1"

    case "$value" in
        \"*\") value="${value#\"}"; value="${value%\"}" ;;
        \'*\') value="${value#\'}"; value="${value%\'}" ;;
    esac

    printf '%s' "$value"
}

repos=("$base_dotfiles")

if [ -f "$dotconfig" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        line="$(trim "$line")"
        [ -n "$line" ] || continue

        case "$line" in
            \#*) continue ;;
        esac

        case "$line" in
            *[[:space:]]\#*)
                line="$(trim "${line%%[[:space:]]#*}")"
                [ -n "$line" ] || continue
                ;;
        esac

        case "$line" in
            -*) ;;
            *) continue ;;
        esac

        value="$(trim "${line#-}")"
        [ -n "$value" ] || continue
        value="$(unquote "$value")"

        case "$value" in
            /home/codar/dotfiles-repos/*)
                name="${value##*/}"
                repo_dir="$profile_dir/repos/$name"
                if [ -d "$repo_dir" ]; then
                    repos+=("$repo_dir")
                fi
                ;;
        esac
    done <"$dotconfig"
fi

rels="$(
    for repo_dir in "${repos[@]}"; do
        [ -d "$repo_dir/.config/shell/software" ] || continue
        (cd "$repo_dir" && find .config/shell/software -type f -print)
    done | sort -u
)"

while IFS= read -r rel; do
    [ -n "$rel" ] || continue

    sources=()
    for repo_dir in "${repos[@]}"; do
        if [ -f "$repo_dir/$rel" ]; then
            sources+=("$repo_dir/$rel")
        fi
    done

    [ "${#sources[@]}" -gt 0 ] || continue

    dst="$HOME/$rel"
    mkdir -p "$(dirname "$dst")"
    tmp="$(mktemp "$(dirname "$dst")/.merge.XXXXXX")"
    awk 'NF && !seen[$0]++' "${sources[@]}" >"$tmp"
    chmod 644 "$tmp"
    mv "$tmp" "$dst"
done <<<"$rels"

if [ -f "$base_dotfiles/.proto/.prototools" ]; then
    mkdir -p "$HOME/.proto"
    ln -sfn "$base_dotfiles/.proto/.prototools" "$HOME/.proto/.prototools"
fi
