# Pairing ShellOS with a remote development server

The remote host serves code-server over authenticated HTTPS. The Mac renders
it in Kitty and uses direct SSH to start or check the server.

## Private SSH inputs

Keep SSH keys and aliases outside the public repository. The Mac needs
direct access to the paired host on its SSH and editor HTTPS ports. The
installer turns off Kitty SSH remote-control forwarding.

The local-only `~/.config/kitty/ssh.conf` needs an entry such as:

```text
hostname <your-remote-host-patterns>
login_shell zsh
forward_remote_control no
```

The SSH alias is case-sensitive and must also match the alias passed to the
last complete ShellOS reinstall. If the alias is renamed or its case changes,
rerun the complete installer with the new spelling. Open the editor from the
Mac with that same alias.

## Installation and updates

Never install, patch, or copy an individual remote component manually. Add any
required fix to an independent ShellOS checkout, validate it, commit and push
it, fast-forward the formal checkout, and run the complete installer from the
formal checkout:

```bash
cd ~/wxg/shellos
git pull --ff-only origin main
./scripts/reinstall-shellos.sh <ssh-alias> [port]
```

The installer replaces the remote tode installation with the release pinned by
`third-party/terminal-code`, reapplies every tracked Tode patch, renders the Linux
form of canonical editor settings, restores the exact extension inventory and
Worktree Review, and installs the tracked remote wrapper. It then installs the
pinned dsh CLI and dsh-tui on the same host and writes the tracked harness
configuration. See `docs/dsh-tui.md`. The private alias,
HTTPS port, and login shell are written to the remote-only
`~/.config/shellos/remote-tode.env`; this file contains connection identity,
not behavior or patch logic.

Internal scripts such as `deploy-remote-tode.sh`,
`install-worktree-review.sh` and `patch-terminal-browser.sh` deliberately
reject direct invocation.

## Fonts and Python defaults

Tode serves its bundled JetBrains Mono font to the editor. The separate
`narasimapandiyan.jetbrainsmono` activation extension is intentionally absent:
it prompts on startup, opens a font directory on the headless remote, and
removes font settings when it deactivates. Canonical editor settings keep
JetBrains Mono enabled without that extension.

The global Python fallback is `python3` from the host PATH. Repositories with
a local environment should select `${workspaceFolder}/.venv/bin/python` in
ignored `.vscode/settings.json`; the environment must match the repository's
current Python requirement. A global workspace-relative `.venv` path is invalid
when the opened folder has no environment. Existing interpreter selections
are saved separately by the Python extension, so select the local interpreter
once after replacing an environment and reload the editor.

## Usage

After reinstalling, open a new Kitty tab and connect with the paired OpenSSH
alias. In that SSH session, run:

```bash
tode <remote-project-path>
```

The wrapper sends the folder path as a terminal user variable. Kitty handles
it only from the active pane whose foreground SSH process uses the paired
alias. Closing the overlay returns to that SSH shell. Server flags such as
`--version` still execute on the remote host.

In a paired Paseo Desktop terminal on macOS, run the same command and click
**Open in Tode**. Paseo confirms the external link before launching Tode in
Kitty. The link carries the workspace path. The Mac chooses the SSH host from
its local ShellOS pairing.

From a local Kitty shell, either command opens the same workspace over HTTPS.
The wrapper prints `tode-remote` for terminals without the handoff, including
older Paseo clients and SSH sessions inside tmux or screen.

```bash
tode-remote <ssh-alias> <remote-project-path>
tode --ssh <ssh-alias> <remote-project-path>
```

Run `tode-remote --check <ssh-alias> <remote-project-path>` to verify TLS and
login without opening an editor. The default HTTPS port is 8791. Both client
commands use the installer-configured port for the paired alias.

The remote server binds the address from the authenticated SSH connection.
Its editor port accepts the authenticated client address and the server
itself. The Mac retrieves the TLS certificate over SSH and uses it to verify
code-server over HTTPS. The login cookie is scoped to the editor origin, and
the general code-server port proxy is disabled. The service stays up after
closing the editor and starts on demand after a reboot.

Worktree Review uses the remote branch and repository. The Review status bar
button closes or reopens its view. `Ctrl+Shift+Q` closes the Tode window.

## Tabs and the ssh kitten

Kitty's cwd-aware actions reconnect over ssh. From a window opened by the ssh
kitten, `new_tab_with_cwd` and `new_window_with_cwd` relaunch the recorded ssh
command on the same host at the same directory, so the canonical kitty config
keeps them off the plain tab chord:

- `⌘T` opens a local tab on the Mac, whichever host the active window is on.
- `⌥⌘T` opens a tab on the active window's host and directory (the reconnect).
- `⌃⇧D` splits keep the active window's host and directory for remote work.
- `⌘W` closes the tab; `confirm_os_window_close -1` asks first while a command
  (ssh counts) is still running, including when the last tab would quit kitty.

With a cwd-inheriting `⌘T`, every new tab lands back in the remote session and
the only route to a local shell is closing the tab that holds the session.

## Troubleshooting policy

### Homebrew update transport

The complete installer bounds stalled Git HTTP transfers with a 30-second
low-speed timeout. If the configured Tsinghua Homebrew mirror fails, it retries
the update through the official GitHub repository using a process-local Git
URL rewrite. Homebrew filters ordinary `GIT_*` environment variables, so the
tracked `scripts/homebrew-git` shim supplies these options with `git -c` via
`HOMEBREW_GIT_PATH`. It does not change the user's configured mirror or global
Git configuration. Failures on other custom remotes are
not redirected. The retry gives the failed updater's children two seconds to
release Homebrew's update lock before starting a new updater. This preflight completes before any Tode installation is
replaced. Run `bash tests/homebrew-update.test.sh` to verify fallback behavior.

### SSH and HTTPS reachability

Kitty identifies the paired host from the local SSH process. Check the alias
with `ssh -G <ssh-alias>` and use the same spelling originally passed to the
installer. For a renamed alias, rerun the full installer to regenerate the
local pairing and `remote-tode.env`.

If the wrapper only prints the local command, open a new Kitty tab and
reconnect using the paired alias. The watcher is attached to newly created
windows. A printed command inside tmux or screen is expected.

If the overlay opens with a connection error, run `tode-remote --check` from
the Mac and check direct reachability of both the SSH and editor ports. The
native server writes its log alongside `server.json` under
`~/.config/shellos/direct/<port>/` on the remote host. Reinstall from the
published ShellOS checkout if a tracked compatibility fix is needed.
