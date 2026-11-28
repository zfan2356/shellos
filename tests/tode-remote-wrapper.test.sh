#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d /tmp/shellos-tode-wrapper-test.XXXXXX)
cleanup() {
  case "$work" in /tmp/shellos-tode-wrapper-test.*) rm -rf -- "$work" ;; esac
}
trap cleanup EXIT

mkdir -p "$work/bin" "$work/home/.config/shellos" "$work/home/.local/bin" \
  "$work/project with spaces"
cat > "$work/home/.config/shellos/remote-tode.env" <<'EOF'
TODE_REMOTE_SSH_HOST='CVM'
EOF
cat > "$work/home/.local/bin/tode-pixel" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" > "$TODE_TEST_ARGS"
exit "${TODE_TEST_STATUS:-0}"
EOF
chmod +x "$work/home/.local/bin/tode-pixel"

run_wrapper() {
  HOME="$work/home" \
    PATH="$work/bin:/usr/bin:/bin" \
    KITTY_LISTEN_ON="${KITTY_LISTEN_ON-}" \
    KITTY_WINDOW_ID="${KITTY_WINDOW_ID-}" \
    TODE_PIXEL_BIN="$work/home/.local/bin/tode-pixel" \
    TODE_TEST_ARGS="$work/args" \
    TODE_TEST_STATUS="${1:-0}" \
    "$REPO/scripts/tode-remote-wrapper" ${2+"$2"}
}

output=$(run_wrapper 0 "$work/project with spaces")
printf '%s\n' "$output" | grep -Fq "Open it from the Mac."
printf '%s\n' "$output" | grep -Fq "tode --ssh 'CVM' '$work/project with spaces'"
if [ -e "$work/args" ]; then
  echo "a folder open must not start the remote GUI" >&2
  exit 1
fi

KITTY_LISTEN_ON=unix:test KITTY_WINDOW_ID=1 \
  output=$(run_wrapper 0 "$work/project with spaces")
printf '%s\n' "$output" | grep -Fq "tode --ssh 'CVM' '$work/project with spaces'"
if [ -e "$work/args" ]; then
  echo "kitty remote control must not launch the editor" >&2
  exit 1
fi

run_wrapper 0 --version >/dev/null
diff -u <(printf '%s\n' --version) "$work/args"

missing=$(run_wrapper 0 "$work/missing" 2>&1 || true)
grep -Fq "no such directory: $work/missing" <<< "$missing"

rm -f "$work/home/.config/shellos/remote-tode.env"
hostless=$(run_wrapper 0 "$work/project with spaces" 2>&1 || true)
grep -Fq "TODE_REMOTE_SSH_HOST is missing" <<< "$hostless"

echo "tode remote wrapper tests: ok"
