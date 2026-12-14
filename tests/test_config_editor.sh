#!/usr/bin/env bash

# Tests the functions behind the hot-macropad-config menus. sudo, udevadm,
# systemctl, pgrep and evtest are faked, and every path points to a temporary directory.

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export tmp

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

mkdir -p "$tmp"/{bin,rules,dev,sys,config}

cat >"$tmp/bin/sudo" <<'EOF'
#!/usr/bin/env bash
[[ -e "$tmp/sudo_denied" ]] && exit 1
[[ "$1" == -v ]] && exit 0
exec "$@"
EOF
# "trigger" keeps the aliases in step with the rule files, like udevd does.
cat >"$tmp/bin/udevadm" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    info)
        event="${!#}"
        cat "$tmp/sys/${event##*/}/properties"
        ;;
    trigger)
        event="${!#}"
        rm -f "$tmp"/dev/macropad_*
        [[ -e "$tmp/rule_does_not_match" ]] && exit 0
        for rule in "$tmp"/rules/*.rules; do
            [[ -e "$rule" ]] || continue
            alias=$(sed -n 's/.*SYMLINK+="input\/\(.*\)".*/\1/p' "$rule")
            ln -s "$tmp/dev/${event##*/}" "$tmp/dev/$alias"
        done
        ;;
esac
EOF
cat >"$tmp/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$tmp/systemctl.log"
EOF
cat >"$tmp/bin/pgrep" <<'EOF'
#!/usr/bin/env bash
cat "$tmp/evtest_processes" 2>/dev/null
EOF
# Like the real one, it lists the supported keys first and then keeps running.
cat >"$tmp/bin/evtest" <<'EOF'
#!/usr/bin/env bash
echo "    Event code 48 (KEY_B)"
echo "Event: time 1.0, type 1 (EV_KEY), code 115 (KEY_VOLUMEUP), value 1"
echo "Event: time 1.1, type 1 (EV_KEY), code 115 (KEY_VOLUMEUP), value 0"
exec sleep 60
EOF
chmod +x "$tmp"/bin/*

add_event() {
    local event="$1" name="$2" uniq="$3"

    mkdir -p "$tmp/sys/$event/device/id"
    touch "$tmp/dev/$event"
    echo 1a2c >"$tmp/sys/$event/device/id/vendor"
    echo 2c27 >"$tmp/sys/$event/device/id/product"
    echo "$name" >"$tmp/sys/$event/device/name"
    echo "$uniq" >"$tmp/sys/$event/device/uniq"
    echo 0003 >"$tmp/sys/$event/device/id/bustype"
    printf '%s\n' ID_INPUT_KEY=1 ID_INPUT_KEYBOARD=1 >"$tmp/sys/$event/properties"
}

real_udevadm=$(command -v udevadm || true)
export PATH="$tmp/bin:$PATH" XDG_CONFIG_HOME="$tmp/config"
# shellcheck source=hot-macropad-config
source "$repo/hot-macropad-config"
RULES_DIR="$tmp/rules" DEV_INPUT="$tmp/dev" SYS_INPUT="$tmp/sys"

# Rules
add_event event1 "Mini Pad" ""
[[ "$(build_rule event1 pad)" == 'SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_KEYBOARD}=="1", ATTRS{id/vendor}=="1a2c", ATTRS{id/product}=="2c27", ATTRS{name}=="Mini Pad", TAG+="systemd", SYMLINK+="input/macropad_pad"' ]] ||
    fail "unexpected rule: $(build_rule event1 pad)"

add_event event2 'Evil", RUN+="/bin/sh [x]|é' 'aa:bb'
rule=$(build_rule event2 evil)
[[ "$rule" == *'ATTRS{name}=="Evil** RUN+**/bin/sh *x**'*'", ATTRS{uniq}=="aa:bb", TAG+="systemd", SYMLINK'* ]] ||
    fail "device name was not neutralized: $rule"

# Telling devices apart
! is_ambiguous event1 || fail "different devices reported as ambiguous"
add_event event3 "Mini Pad" ""
is_ambiguous event1 || fail "identical devices not reported as ambiguous"
echo ID_INPUT_KEY=1 >"$tmp/sys/event3/properties"
! is_ambiguous event1 || fail "separate key device reported as ambiguous"
[[ "$(build_rule event3 knob)" == *'ENV{ID_INPUT_KEY}=="1", ENV{ID_INPUT_KEYBOARD}!="1"'* ]] ||
    fail "key device has a keyboard rule: $(build_rule event3 knob)"

# Older udevadm versions have no "verify".
if "$real_udevadm" verify --help >/dev/null 2>&1; then
    { build_rule event1 pad; build_rule event2 evil; build_rule event3 knob; } >"$tmp/check.rules"
    "$real_udevadm" verify --no-style "$tmp/check.rules" >/dev/null ||
        fail "udevadm rejects the rules"
fi

add_event event4 "Power Button" ""
echo ID_INPUT_KEY=1 >"$tmp/sys/event4/properties"
echo 0019 >"$tmp/sys/event4/device/id/bustype"
add_event event5 "Mouse" ""
printf '%s\n' ID_INPUT_KEY=1 ID_INPUT_MOUSE=1 >"$tmp/sys/event5/properties"
[[ "$(list_key_devices)" == $'event1\nevent2\nevent3' ]] ||
    fail "unexpected device list: $(list_key_devices)"

echo "123 evtest --grab $tmp/dev/event1" >"$tmp/evtest_processes"
is_in_use event1 || fail "grabbed device not reported as in use"
rm "$tmp/evtest_processes"
! is_in_use event1 || fail "free device reported as in use"

# Aliases
mkdir -p "$CONFIG_ROOT"/{default,streaming}
for alias in "" default streaming "a b" ../x Pad a-b; do
    ! check_alias "$alias" >/dev/null || fail "alias accepted: '$alias'"
done
check_alias pad || fail "valid alias rejected"

# Adding a device
touch "$tmp/sudo_denied"
! install_rule event1 pad || fail "install_rule succeeded without sudo"
[[ -z "$(ls "$RULES_DIR")" ]] || fail "rule written without sudo"
rm "$tmp/sudo_denied"

touch "$tmp/rule_does_not_match"
! install_rule event1 pad >/dev/null || fail "non-matching rule was accepted"
[[ -z "$(ls "$RULES_DIR")" ]] || fail "non-matching rule was not rolled back"
rm "$tmp/rule_does_not_match"

install_rule event1 pad || fail "install_rule failed"
install_service pad || fail "install_service failed"
drop_in="$(drop_in_dir pad)/$DROP_IN_NAME"
grep -Fxq 'ExecStart=/usr/bin/hot-macropad %i default "%E/hot_macropad/pad"' "$drop_in" ||
    fail "unexpected drop-in: $(cat "$drop_in")"
for line in BindsTo WantedBy; do
    grep -Fxq "$line=dev-input-macropad_pad.device" "$drop_in" ||
        fail "service does not follow the device: $(cat "$drop_in")"
done
grep -Fxq 'IgnoreOnIsolate=yes' "$repo/hot-macropad@.service" ||
    fail "service does not start at login with the device plugged in"
grep -Fxq -- '--user enable --now hot-macropad@dev-input-macropad_pad.service' "$tmp/systemctl.log" ||
    fail "service was not enabled"
[[ "$(list_devices)" == pad ]] || fail "device is not listed"
! check_alias pad >/dev/null || fail "alias can be used twice"
is_in_use event1 || fail "device can be added twice"

# Pages
[[ "$(list_pages "$CONFIG_ROOT")" == $'default\nstreaming' ]] ||
    fail "unexpected shared pages: $(list_pages "$CONFIG_ROOT")"
create_page "$CONFIG_ROOT/pad" page1 || fail "create_page failed"
! create_page "$CONFIG_ROOT/pad" page1 >/dev/null || fail "page created twice"
! create_page "$CONFIG_ROOT/pad" ../page2 >/dev/null || fail "page created outside"
for page in default .. "" ../streaming; do
    ! delete_page "$CONFIG_ROOT/pad" "$page" >/dev/null || fail "page deleted: '$page'"
done
delete_page "$CONFIG_ROOT/pad" page1 || fail "delete_page failed"
[[ "$(list_pages "$CONFIG_ROOT/pad")" == default ]] || fail "page was not deleted"

# Keys
: >"$tmp/systemctl.log"
[[ "$(read_key pad)" == KEY_VOLUMEUP ]] || fail "pressed key was not detected"
[[ "$(tail -n 1 "$tmp/systemctl.log")" == '--user start hot-macropad@dev-input-macropad_pad.service' ]] ||
    fail "service was not restarted after reading a key"

page="$CONFIG_ROOT/pad/default"
EDITOR="touch -c" VISUAL="" edit_script "$page/KEY_B.sh" || fail "edit_script failed"
[[ -x "$page/KEY_B.sh" ]] || fail "new script is not executable"
touch "$page/KEY_B.config.sh" "$page/notes.sh"
[[ "$(list_keys "$page")" == KEY_B ]] || fail "unexpected keys: $(list_keys "$page")"
for key in "" A KEY_ key_a ../KEY_A "KEY_A B"; do
    ! is_key_name "$key" || fail "key name accepted: '$key'"
done

config="$page/KEY_B.config"
printf '# note' >"$config"
toggle_option "$config" sync
toggle_option "$config" lock-insensitive
[[ "$(cat "$config")" == $'# note\nsync\nlock-insensitive' ]] || fail "options: $(cat "$config")"
toggle_option "$config" sync
[[ "$(cat "$config")" == $'# note\nlock-insensitive' ]] || fail "options: $(cat "$config")"
rm "$config"
toggle_option "$config" sync
toggle_option "$config" sync
[[ ! -e "$config" ]] || fail "empty config file was kept"

# Removing a device
echo '[Service]' >"$(drop_in_dir pad)/override.conf"
touch "$tmp/sudo_denied" "$CONFIG_ROOT/pad/default/KEY_A.sh"
! remove_device pad || fail "remove_device succeeded without sudo"
[[ -e "$(rule_file pad)" && -e "$drop_in" ]] || fail "device changed without sudo"
rm "$tmp/sudo_denied"

remove_device pad || fail "remove_device failed"
[[ ! -e "$(rule_file pad)" && ! -e "$drop_in" ]] || fail "device was not removed"
[[ -e "$(drop_in_dir pad)/override.conf" ]] || fail "user override was deleted"
[[ -e "$CONFIG_ROOT/pad/default/KEY_A.sh" ]] || fail "key scripts were deleted"
check_alias pad || fail "removed device cannot be added again"

echo "OK"
