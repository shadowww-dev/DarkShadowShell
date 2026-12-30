#!/usr/bin/env python3
"""Install the Umbriel profile and keep an undo copy of the exact files changed."""

import filecmp
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile


def files_under(source, destination):
    for path in sorted(source.rglob("*")):
        if path.is_file():
            yield path, destination / path.relative_to(source)


def atomic_copy(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as file:
        temporary = Path(file.name)
    try:
        shutil.copy2(source, temporary)
        os.replace(temporary, destination)
    finally:
        temporary.unlink(missing_ok=True)


def restore(backup):
    home = Path((backup / "home").read_text())
    for name, saved in reversed(json.loads((backup / "manifest.json").read_text())):
        destination = home / name
        if not destination.parent.resolve().is_relative_to(home):
            raise ValueError(f"Destination is outside the home directory: {destination}")
        if saved:
            atomic_copy(backup / "files" / name, destination)
        else:
            destination.unlink(missing_ok=True)


def install(root, stage, prefix):
    home = Path.home().resolve()
    config = home / ".config"
    share = home / ".local/share/rice"
    defaults = config / "rice"
    prefix_file = stage / "umbriel-prefix"
    prefix_file.write_text(str(prefix) + "\n")

    notifications = stage / "cc.json"
    notifications.write_text('{"engine": "shell"}\n')

    bar = stage / "bar.json"
    bar.write_text(json.dumps({
        "style": "dynamic",
        "position": "top",
        "height": 38,
        "workspaces": 5,
        "layout": {
            "left": ["workspaces"],
            "center": ["island"],
            "right": ["music", "tray", "volume", "notifications", "power"],
        },
    }, indent=2) + "\n")

    payload = [
        *files_under(root / "bin", home / ".local/bin"),
        *files_under(root / "quickshell", config / "quickshell"),
        *files_under(root / "sounds", share / "sounds"),
        *files_under(stage / "liquid-glass", config / "umbriel/liquid-glass"),
        (root / "assets/icon.png", share / "icon.png"),
        (root / "VERSION", defaults / "version"),
        (root / "wallpapers/fuji-dusk.jpg", share / "umbriel-wallpaper.jpg"),
        (root / "install/checksums.txt", share / "checksums.txt"),
        (prefix_file, defaults / "umbriel-prefix"),
    ]
    for source, destination in [
        *files_under(root / "settings/rice", defaults),
        (bar, defaults / "bar.json"),
        (notifications, defaults / "cc.json"),
        (stage / "darkshadow.toml", config / "umbriel/darkshadow.toml"),
    ]:
        if not destination.exists() and not destination.is_symlink():
            payload.append((source, destination))

    changes = []
    destinations = set()
    for source, destination in payload:
        if destination in destinations:
            continue
        destinations.add(destination)
        if destination.is_symlink() or not destination.parent.resolve().is_relative_to(home):
            raise ValueError(f"Refusing to replace a symlink: {destination}")
        if destination.exists():
            if not destination.is_file():
                raise ValueError(f"Destination is not a regular file: {destination}")
            if (filecmp.cmp(source, destination, shallow=False)
                    and stat.S_IMODE(source.stat().st_mode) == stat.S_IMODE(destination.stat().st_mode)):
                continue
        changes.append((source, destination, destination.exists()))

    validate = [prefix / "bin/umbriel", "config", "validate", "-c", config / "umbriel/darkshadow.toml"]
    if not changes:
        subprocess.run(validate, check=True)
        print("DarkShadow Umbriel is already installed.")
        return

    backup = Path(tempfile.mkdtemp(prefix="darkshadow-umbriel-backup-", dir=home))
    (backup / "home").write_text(str(home))
    shutil.copy2(Path(__file__), backup / "rollback.py")
    manifest = []
    for _, destination, existed in changes:
        relative = destination.relative_to(home)
        if existed:
            atomic_copy(destination, backup / "files" / relative)
        manifest.append((str(relative), existed))
    (backup / "manifest.json").write_text(json.dumps(manifest, indent=2))

    try:
        for source, destination, _ in changes:
            atomic_copy(source, destination)
        subprocess.run(validate, check=True)
    except (OSError, subprocess.CalledProcessError):
        restore(backup)
        raise
    print(f"Installed {len(changes)} files. Undo: python3 '{backup / 'rollback.py'}'")


if __name__ == "__main__":
    if len(sys.argv) == 1:
        restore(Path(__file__).resolve().parent)
    else:
        install(*map(Path, sys.argv[1:]))
