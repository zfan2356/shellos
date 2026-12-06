#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d /tmp/shellos-tode-wrapper-test.XXXXXX)
work=$(cd "$work" && pwd -P)
cleanup() {
  case "$work" in /tmp/shellos-tode-wrapper-test.*|/private/tmp/shellos-tode-wrapper-test.*) rm -rf -- "$work" ;; esac
}
trap cleanup EXIT

mkdir -p "$work/bin" "$work/home/.config/shellos" "$work/home/.local/bin" \
  "$work/project with 'quotes'"
project="$work/project with 'quotes'"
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
    TODE_PIXEL_BIN="$work/home/.local/bin/tode-pixel" \
    TODE_TEST_ARGS="$work/args" \
    TODE_TEST_STATUS="${1:-0}" \
    "$REPO/scripts/tode-remote-wrapper" ${2+"$2"}
}

output=$(run_wrapper 0 "$project")
[[ "$output" == "Mac Kitty launcher: tode-remote 'CVM' '$work/project with '\\''quotes'\\'''" ]]
[[ ! -e "$work/args" ]]

python3 - "$REPO/scripts/tode-remote-wrapper" "$work/home" "$project" <<'PY'
import base64
import errno
import os
import pty
import sys

exe, home, project = sys.argv[1:]
expected = b"\x1b]1337;SetUserVar=shellos_tode=" + base64.b64encode(os.fsencode(project)) + b"\x07"
for term, tmux, emits in (("xterm-kitty", "", True), ("xterm", "", False), ("xterm-kitty", "test", False)):
    pid, fd = pty.fork()
    if pid == 0:
        env = dict(os.environ, HOME=home, TERM=term, SSH_TTY="/dev/pts/test", TMUX=tmux, STY="")
        os.execve(exe, [exe, project], env)
    output = bytearray()
    try:
        while chunk := os.read(fd, 4096):
            output.extend(chunk)
    except OSError as error:
        if error.errno != errno.EIO:
            raise
    finally:
        os.close(fd)
    assert os.waitpid(pid, 0)[1] == 0, output
    assert (expected in output) == emits, output
PY

run_wrapper 0 --version >/dev/null
diff -u <(printf '%s\n' --version) "$work/args"

missing=$(run_wrapper 0 "$work/missing" 2>&1 || true)
grep -Fq "no such directory: $work/missing" <<< "$missing"

rm -f "$work/home/.config/shellos/remote-tode.env"
hostless=$(run_wrapper 0 "$project" 2>&1 || true)
grep -Fq "TODE_REMOTE_SSH_HOST is missing" <<< "$hostless"

echo "tode remote wrapper tests: ok"
