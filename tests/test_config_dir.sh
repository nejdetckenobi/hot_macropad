#!/usr/bin/env bash

# Runs the daemon against a fake evtest, so no input device is needed.

set -euo pipefail

daemon="$(cd "$(dirname "$0")/.." && pwd)/hot-macropad"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

mkdir -p "$tmp/bin" "$tmp/config/default"

cat >"$tmp/bin/evtest" <<'EOF'
#!/usr/bin/env bash
echo "Event: time 1.0, type 1 (EV_KEY), code 30 (KEY_A), value 0"
EOF
cat >"$tmp/config/default/KEY_A.sh" <<'EOF'
#!/usr/bin/env bash
echo "custom config script ran"
EOF
printf '%s\n' sync lock-insensitive >"$tmp/config/default/KEY_A.config"
chmod +x "$tmp/bin/evtest" "$tmp/config/default/KEY_A.sh"

export PATH="$tmp/bin:$PATH"

output=$("$daemon" /dev/null default "$tmp/config" 2>&1) ||
    fail "daemon rejected config_dir: $output"
[[ "$output" == *"custom config script ran"* ]] ||
    fail "script in config_dir did not run: $output"

if output=$("$daemon" /dev/null default "$tmp/config" extra 2>&1); then
    fail "daemon accepted four arguments"
fi
[[ "$output" == *"Usage:"* ]] || fail "no usage message for four arguments: $output"

echo "OK"
