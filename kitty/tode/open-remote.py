from pathlib import Path

from kittens.ssh.utils import get_connection_data
from kitty.constants import config_dir
from kitty.launch import launch, parse_launch_args


def on_set_user_var(boss, window, data):
    if data["key"] != "shellos_tode" or boss.active_window is not window:
        return
    folder = data["value"]
    if not folder or not folder.startswith("/") or any(ord(c) < 32 or c == "\x7f" for c in folder):
        return
    try:
        peer, port = (Path(config_dir) / "tode/peer").read_text().split()
    except (OSError, ValueError):
        return

    # Trust the locally observed SSH destination, never a host from OSC output.
    for process in window.child.foreground_processes:
        args = process["cmdline"]
        if not args or Path(args[0]).name != "ssh":
            continue
        if "--" in args:
            args = args[:args.index("--") + 2]
        connection = get_connection_data(args)
        if connection and connection.hostname == peer and connection.port is None:
            break
    else:
        return

    tab = window.tabref()
    if tab is None:
        return
    opts, command = parse_launch_args([
        "--type=overlay-main",
        f"--next-to=id:{window.id}",
        f"--title=tode {Path(folder).name or '/'}",
        "/bin/sh", "-c",
        '"$HOME/.local/bin/tode-remote" "$@" || { '
        'code=$?; printf "\\nPress Enter to close this overlay..."; read -r _; exit "$code"; }',
        "tode-remote", peer, folder, port,
    ])
    launch(boss, opts, command, target_tab=tab, force_target_tab=True)
