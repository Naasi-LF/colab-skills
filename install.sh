#!/bin/sh
set -eu
: "${HOME:?HOME is required}"
case "${1-}" in
    --check) check=1 ;;
    '') check=0 ;;
    *) echo "Usage: sh install.sh [--check]" >&2; exit 2 ;;
esac
[ "$#" -le 1 ] || exit 2

# Release builds include the same file inline for standalone offline use.
skill() {
    cat "$(dirname "$0")/skills/colab/SKILL.md"
}
payload=$(skill)
[ -n "$payload" ] || { echo "Empty SKILL.md" >&2; exit 1; }
status=0

install_skill() {
    app=$1
    dir=$2/colab
    if [ -n "${3-}" ] && [ ! -e "$dir" ] && [ ! -L "$dir" ] && [ -f "$3/colab/SKILL.md" ]; then
        dir=$3/colab
    fi
    dest=$dir/SKILL.md
    if [ -f "$dest" ] && printf '%s\n' "$payload" | cmp -s - "$dest"; then
        echo "$app  OK  $dest"
    elif [ -e "$dest" ] || [ -L "$dest" ] || [ -L "$dir" ]; then
        echo "$app  CONFLICT  Preserved existing file or link: $dest" >&2
        status=1
    elif [ "$check" = 1 ]; then
        echo "$app  MISSING  $dest"
        status=1
    else
        mkdir -p "$dir"
        (set -C; printf '%s\n' "$payload" > "$dest")
        echo "$app  INSTALLED  $dest"
    fi
}

install_skill Antigravity "$HOME/.gemini/config/skills" "$HOME/.gemini/antigravity/skills"
install_skill "Claude Code" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"
install_skill Codex "$HOME/.agents/skills" "${CODEX_HOME:-$HOME/.codex}/skills"

if ! command -v colab >/dev/null 2>&1; then
    echo "Colab CLI not found. To run Colab jobs, install it separately: uv tool install google-colab-cli"
fi
exit "$status"
