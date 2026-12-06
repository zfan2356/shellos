"""Migrate old ShellOS Kitty SSH config while keeping private identity settings."""
from pathlib import Path
import re
import sys


def configure(text):
    return re.sub(
        r"(?m)^([ \t]*forward_remote_control)[ \t]+yes([ \t]*(?:#.*)?)$",
        r"\1 no\2",
        text,
    )


if __name__ == "__main__":
    path = Path(sys.argv[1])
    if path.exists():
        old = path.read_text()
        new = configure(old)
        if new != old:
            path.write_text(new)
