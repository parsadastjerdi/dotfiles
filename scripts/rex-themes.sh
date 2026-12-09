#!/bin/bash
# Import terminal themes into Rex from terminalcolors.com.
#
# Usage:
#   scripts/rex-themes.sh                # import themes listed in scripts/rex-themes.txt
#   scripts/rex-themes.sh deus/default   # import one or more themes directly
#
# Each theme is a Ghostty theme file stored under scripts/rex-themes/. If a
# listed theme has no local file yet, it is downloaded from terminalcolors.com.
# Imports go through the Rex app, so Rex for Mac must be running with Remote
# Control enabled (Settings > Server > Client Info).

set -euo pipefail

cd "$(dirname "$0")/.."

LIST_FILE="scripts/rex-themes.txt"
THEMES_DIR="scripts/rex-themes"
BASE_URL="https://terminalcolors.com/downloads/ghostty"
CACHE_DIR="${TMPDIR:-/tmp}/rex-themes"

themes=()
if [ "$#" -gt 0 ]; then
    themes=("$@")
else
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(printf '%s' "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        [ -z "$line" ] && continue
        themes+=("$line")
    done < "$LIST_FILE"
fi

if [ "${#themes[@]}" -eq 0 ]; then
    echo "No themes listed in $LIST_FILE." >&2
    exit 1
fi

client="$(rex client ls --json 2>/dev/null | jq -r '.clients[] | select(.info.kind == "app") | .client_id' | head -1)"
if [ -z "$client" ]; then
    echo "No Rex app is connected. Open Rex for Mac and try again." >&2
    exit 1
fi

mkdir -p "$CACHE_DIR"

for theme in "${themes[@]}"; do
    slug="${theme//\//-}"
    file="$THEMES_DIR/$slug"

    if [ ! -f "$file" ]; then
        file="$CACHE_DIR/$slug"
        echo "Fetching $theme..."
        if ! curl -fsSL "$BASE_URL/$slug" -o "$file"; then
            echo "  Skipping $theme: download failed." >&2
            continue
        fi
    fi

    echo "Importing $theme..."
    if ! output="$(rex -C "$client" do client.theme.import path="$file" 2>&1)"; then
        echo "  Import failed: $output" >&2
        if printf '%s' "$output" | grep -q "not accepting actions"; then
            echo "  Enable Remote Control in Rex: Settings > Server > Client Info." >&2
            exit 1
        fi
    fi
done
