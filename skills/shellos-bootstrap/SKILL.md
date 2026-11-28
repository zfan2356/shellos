---
name: shellos-bootstrap
description: Install or restore the complete ShellOS kitty and terminal-code/tode environment from a clean, published shellos main checkout, including tracked patches, extensions, skills, and the paired remote host. Use for a fresh machine, recovery, reinstall, or post-upgrade restoration.
---

# ShellOS bootstrap

Bootstrap is not a collection of manual installation steps. The committed
repository and its one complete reinstall script define the environment.

## Source and safety requirements

- Use the formal checkout at `~/wxg/shellos` on branch `main`.
- Do not edit installed files or apply a command from notes as a patch.
- Do not call helper scripts individually or install only the affected
  component.
- All patches and platform workarounds must already be committed and pushed.
- Only SSH keys, private host aliases, the generated remote alias file, and
  other true secrets may remain outside the repository.

If a new fix is needed, stop the bootstrap and follow the repository-change
workflow in `skills/shellos/SKILL.md`: independent checkout, validation,
commit, push, formal fast-forward pull, and then restart this full reinstall.

## Prerequisites

The local host is macOS arm64 with Homebrew, Git, curl, Node/npx, and Python 3.
The paired host is reachable by an SSH alias and supports Linux x64
or arm64. Keep private connection data in the user's SSH config and
`~/.config/kitty/ssh.conf`, never in the public repository.

The official tode CDN may be unavailable. The repository installer downloads
the GitHub release matching the committed `third-party/terminal-code` tag and
checks it against the matching versioned release manifest. Kitty must match
the committed `third-party/kitty` tag.

## Complete install

For a fresh checkout:

```bash
git clone --recurse-submodules https://github.com/zfan2356/shellos.git ~/wxg/shellos
cd ~/wxg/shellos
```

For an existing formal checkout, first ensure it is on clean `main`. Then run:

```bash
./scripts/reinstall-shellos.sh <ssh-alias> [port]
```

The script itself performs `git pull --ff-only origin main`, verifies exact
agreement with `origin/main`, initializes committed submodule pins, and refuses
a dirty or divergent checkout. If a preceding pull changed a submodule pin,
the temporary superproject `M` entry is expected; the installer updates it to
the committed pin but still rejects real uncommitted files inside submodules.

It then completely reinstalls the ShellOS-managed local environment:

- pinned kitty and the configured font;
- pinned tode from its checked release;
- canonical kitty, tode, Cursor, shortcut, and theme files as copies;
- the tracked renderer-freeze and Cmd/Ctrl-right-click patches plus macOS App Nap setting;
- the committed extension inventory and bundled Worktree Review extension;
- the `shellos` and `shellos-bootstrap` skills from the formal checkout;
- the remote launcher helper.

If an existing kitty application is not owned by the Homebrew cask receipt,
the installer first moves that bundle into the timestamped ShellOS backup and
then installs the pinned cask; never remove the application manually.

The same command always completely reinstalls the paired remote's pinned tode,
tracked renderer patch, generated Linux editor configuration, exact extension
inventory, Worktree Review, and remote wrapper. On that same host it also
installs the pinned `@deepseek-ai/dsh` CLI and `@deepseek-harness-tui/dsh-tui`
plugin and replaces `$DSH_HOME/settings.yaml` and the profile
`cordis.patch.yml` with the tracked repository copies; `DEEPSEEK_API_KEY`
stays per machine and is never copied. The installer refuses to run
without the SSH alias so a local-only deployment cannot be mistaken for a
complete ShellOS reinstall.

Large platform-specific extensions are resolved from official Visual Studio
Marketplace metadata and downloaded from its official CDN by the full
installer. Do not invoke that internal downloader or install a VSIX manually.

## Verify

After the command completes, verify:

```bash
git status --short
test "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)"
tode --version
kitty --version
```

The versions must match the exact tags checked out in
`third-party/terminal-code` and `third-party/kitty`. The complete installer
also verifies both tracked patch markers, App Nap setting, local and remote
Worktree Review installation, the remote tode version, and the remote dsh
installation (`dsh-tui doctor` must report the pinned profile, the tracked
settings must be byte-identical, and the launcher symlink must resolve into
the profile).

Open the remote editor from the Mac:

```bash
tode --ssh <ssh-alias> <project-path>
```

The Mac connects to code-server on the remote loopback. Do not enable kitty
`forward_remote_control`; the remote `tode <project-path>` command only prints
this local invocation. Worktree Review follows the opened repository and
current Git branch automatically, and opens the saved layout immediately when
enabled. Tode `v0.2.0` does not forward a trailing `--review` through its
native SSH transport. See `docs/remote-server.md`.
