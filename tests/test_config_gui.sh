#!/usr/bin/env bash

# Tests the zenity parts of hot-macropad-config-gui with a fake zenity.

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export tmp

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

mkdir "$tmp/bin"
# Every call takes the next line of $tmp/answers. "cancel" stands for Cancel.
cat >"$tmp/bin/zenity" <<'EOF2'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$tmp/arguments"
[[ " $* " == *" --progress "* ]] && { cat; touch "$tmp/progress_closed"; exit; }
answer=$(head -n 1 "$tmp/answers")
sed -i 1d "$tmp/answers"
[[ "$answer" == cancel ]] && exit 1
printf '%b\n' "$answer"
EOF2
cat >"$tmp/bin/sudo" <<'EOF2'
#!/usr/bin/env bash
[[ "$1" == -A && "$("$SUDO_ASKPASS" "Password: ")" == secret ]]
EOF2
chmod +x "$tmp"/bin/*

export PATH="$tmp/bin:$PATH" XDG_CONFIG_HOME="$tmp/config"
# shellcheck source=hot-macropad-config-gui
source "$repo/hot-macropad-config-gui"

answers() { printf '%s\n' "$@" >"$tmp/answers"; }

# Menus
answers "" " -page"
[[ "$(menu "Pages:" + "Create a page" -page "-1 scripts")" == -page ]] ||
    fail "menu did not ask again or returned the wrong row"
! grep -Exq -- '-page|-1 scripts' "$tmp/arguments" || fail "a row can be read as an option"
answers cancel
! menu "Pages:" a b || fail "cancelled menu succeeded"
answers cancel
! confirm "Sure?" || fail "cancelled question was confirmed"

# Editing a script
script="$tmp/KEY_A.sh"
answers '#!/bin/sh\necho "a & b"'
edit_script "$script" || fail "edit_script failed"
[[ -x "$script" && "$(cat "$script")" == $'#!/bin/sh\necho "a & b"' ]] ||
    fail "script was not saved: $(cat "$script")"
answers cancel
edit_script "$script" || fail "cancelled edit reported as a failure"
[[ "$(cat "$script")" == $'#!/bin/sh\necho "a & b"' ]] || fail "cancelled edit changed the script"

# Reading a key
read_key() { echo KEY_B; }
[[ "$(ask_key pad)" == KEY_B ]] || fail "pressed key was not returned"
for _ in {1..50}; do
    [[ -e "$tmp/progress_closed" ]] && break
    sleep 0.1
done
[[ -e "$tmp/progress_closed" ]] || fail "the dialog stayed open after the key press"

# The script is its own password prompt for sudo
answers secret
get_sudo || fail "password was not passed to sudo"
answers cancel
! get_sudo || fail "get_sudo succeeded without a password"

echo "OK"
