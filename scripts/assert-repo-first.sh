#!/usr/bin/env bash
# Refuse deployment from uncommitted or unpushed ShellOS state.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
REMOTE_REF="${SHELLOS_DEPLOY_REF:-origin/main}"

if [[ "${SHELLOS_FULL_REINSTALL:-}" != 1 ]]; then
  echo "do not deploy selectively; run $REPO/scripts/reinstall-shellos.sh" >&2
  exit 1
fi

required=(
  scripts/assert-repo-first.sh
  scripts/homebrew-git
  scripts/apply-tode-patches.sh
  scripts/patch-terminal-browser.sh
  scripts/patch-terminal-browser-ssh-reconnect.sh
  scripts/install-kitty-release.sh
  scripts/tode-extension-inventory.sh
  scripts/tode-remote
  scripts/tode-open-paired
  scripts/tode-remote-wrapper
  scripts/tode-direct-server.py
  scripts/tode-direct-browser.cjs
  scripts/prepare-direct-assets.py
  scripts/patch-tode-direct.sh
  scripts/ssh-direct.sh
  scripts/configure-kitty-ssh.py
  kitty/tode/open-remote.py
  scripts/patch-terminal-browser-startup.sh
  scripts/patch-terminal-browser-drag.sh
  scripts/patch-tode-ready-url.sh
  scripts/patch-tode-theme.sh
  scripts/patch-tode-cmd-right-click.sh
  scripts/patch-tode-worktree-review-click.sh
)

for file in "${required[@]}"; do
  git -C "$REPO" ls-files --error-unmatch "$file" >/dev/null 2>&1 || {
    echo "refusing deployment: required script is not tracked: $file" >&2
    exit 1
  }
done

if [[ -n "$(git -C "$REPO" status --porcelain --untracked-files=all)" ]]; then
  echo "refusing deployment: ShellOS working tree is not clean" >&2
  echo "commit and push every intended change before deploying" >&2
  exit 1
fi

head_commit=$(git -C "$REPO" rev-parse HEAD)
remote_commit=$(git -C "$REPO" rev-parse --verify "$REMOTE_REF^{commit}" 2>/dev/null) || {
  echo "refusing deployment: missing $REMOTE_REF; fetch and pull first" >&2
  exit 1
}

if [[ "$head_commit" != "$remote_commit" ]]; then
  echo "refusing deployment: HEAD does not match $REMOTE_REF" >&2
  echo "push the change, then pull it into this checkout before deploying" >&2
  exit 1
fi

echo "repo-first check passed: $head_commit"
