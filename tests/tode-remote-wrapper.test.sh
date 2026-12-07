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
from urllib.parse import urlencode

exe, home, project = sys.argv[1:]
kitty = b"\x1b]1337;SetUserVar=shellos_tode=" + base64.b64encode(os.fsencode(project)) + b"\x07"
url = "shellos-tode://open?" + urlencode({"path": project})
paseo = f"\x1b]8;;{url}\x1b\\Open in Tode\x1b]8;;\x1b\\".encode()
cases = (
    ({"TERM": "xterm-kitty", "SSH_TTY": "/dev/pts/test"}, kitty),
    ({"TERM": "xterm", "SSH_TTY": "/dev/pts/test"}, None),
    ({"TERM": "xterm-kitty", "SSH_TTY": "/dev/pts/test", "TMUX": "test"}, None),
    ({"PASEO_TERMINAL_ID": "test-terminal"}, paseo),
    ({"TERM": "xterm-kitty", "SSH_TTY": "/dev/pts/test", "PASEO_TERMINAL_ID": "test-terminal"}, paseo),
)
for settings, expected in cases:
    pid, fd = pty.fork()
    if pid == 0:
        env = dict(os.environ, HOME=home, TERM="xterm-256color", SSH_TTY="", TMUX="", STY="", PASEO_TERMINAL_ID="")
        env.update(settings)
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
    assert (kitty in output) == (expected == kitty), output
    assert (paseo in output) == (expected == paseo), output
PY

run_wrapper 0 --version >/dev/null
diff -u <(printf '%s\n' --version) "$work/args"

missing=$(run_wrapper 0 "$work/missing" 2>&1 || true)
grep -Fq "no such directory: $work/missing" <<< "$missing"

rm -f "$work/home/.config/shellos/remote-tode.env"
hostless=$(run_wrapper 0 "$project" 2>&1 || true)
grep -Fq "TODE_REMOTE_SSH_HOST is missing" <<< "$hostless"

echo "tode remote wrapper tests: ok"
