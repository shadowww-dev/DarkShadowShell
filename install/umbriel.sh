#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# This revision is newer than the v1.1.0 release and supports layer backdrop shaders.
revision=f1a614449af2996c4ba33a54685dc494629218ba
runtime="$HOME/.local/opt/darkshadow-umbriel-$revision"
prefix=""
skip_packages=0
dry=0
yes=0

for arg in "$@"; do
    case "$arg" in
        --wm=umbriel) ;;
        --umbriel-prefix=*) prefix="${arg#*=}" ;;
        --no-packages) skip_packages=1 ;;
        -n|--dry-run) dry=1 ;;
        -y|--yes) yes=1 ;;
        -h|--help)
            echo "Usage: ./install.sh --wm=umbriel [--yes] [--dry-run] [--no-packages] [--umbriel-prefix=PATH]"
            exit 0 ;;
        *) printf 'Unsupported Umbriel install option: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

if (( EUID == 0 )); then
    echo "Run the installer as your normal desktop user." >&2
    exit 1
fi

if (( dry )); then
    printf '%s\n' 'Install the DarkShadow Umbriel profile, glass shaders, Quickshell components and user scripts.' \
        "Use a compatible Umbriel prefix or build upstream revision $revision locally." \
        'Keep existing compositor configs and save replaced files in a restorable backup.'
    exit 0
fi

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
if [[ "$config_dir" != "$HOME/.config" ]]; then
    echo "DarkShadow currently installs its Quickshell and rice settings under ~/.config. Use the default XDG_CONFIG_HOME." >&2
    exit 1
fi

if (( !yes )) && [[ -t 0 ]]; then
    read -r -p "Install the DarkShadow Umbriel session in $HOME? [y/N] " answer
    [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || exit 0
fi

if (( !skip_packages )); then
    if ! command -v pacman >/dev/null; then
        echo "Automatic dependencies are available on Arch/CachyOS. On other distributions install dependencies first and use --no-packages." >&2
        exit 1
    fi
    packages=(git base-devel meson ninja python python-tomlkit wlroots0.20 wayland wayland-protocols
        libxkbcommon libinput libei systemd-libs pixman libdrm libdisplay-info cairo pango libpng
        tomlplusplus nlohmann-json libxcb xcb-util-wm libglvnd mesa lcms2 jemalloc xorg-xwayland
        qt6-multimedia qt6-svg awww matugen kitty jq fd grim slurp libnotify wl-clipboard cliphist
        pipewire wireplumber ttf-jetbrains-mono-nerd ttf-material-symbols-variable)
    if ! command -v qs >/dev/null; then packages+=(quickshell); fi
    missing=()
    for package in "${packages[@]}"; do pacman -Qq "$package" >/dev/null 2>&1 || missing+=("$package"); done
    if (( ${#missing[@]} )); then
        options=(--needed)
        if (( yes )); then options+=(--noconfirm); fi
        sudo pacman -S "${options[@]}" "${missing[@]}"
    fi
fi

for cmd in python3 qs awww awww-daemon; do
    if ! command -v "$cmd" >/dev/null; then printf 'Missing dependency: %s\n' "$cmd" >&2; exit 1; fi
done

workspace=$(mktemp -d)
trap 'rm -rf -- "$workspace"' EXIT
prepare_profile() {
    local candidate="$1"
    local effect="$candidate/share/umbriel/effects/backdrop/liquid-glass/effect.toml"
    [[ -x "$candidate/bin/umbriel" && -x "$candidate/bin/start-umbriel" && -r "$effect" ]] || return 1
    cp -a "$root/config/umbriel/liquid-glass" "$workspace/"
    python3 - "$root/config/umbriel/darkshadow.toml" "$workspace/darkshadow.toml" "$effect" <<'PY'
import json
from pathlib import Path
import sys
template, target, effect = sys.argv[1:]
includes = ["liquid-glass/effect.toml", effect, "liquid-glass/layers.toml"]
Path(target).write_text("[include]\nfiles = " + json.dumps(includes) + "\n\n" + Path(template).read_text())
PY
    "$candidate/bin/umbriel" config validate -c "$workspace/darkshadow.toml"
}

if [[ -n "$prefix" ]]; then
    prefix="$(cd "$prefix" && pwd)"
    prepare_profile "$prefix" || { echo "Incompatible Umbriel prefix: $prefix" >&2; exit 1; }
else
    for candidate in "$runtime" "$HOME/.local/opt/umbriel-glass" /usr; do
        if prepare_profile "$candidate" >"$workspace/probe.log" 2>&1; then prefix="$candidate"; break; fi
    done
    if [[ -z "$prefix" ]]; then
        for cmd in git meson ninja; do command -v "$cmd" >/dev/null || { echo "Missing build dependency: $cmd" >&2; exit 1; }; done
        git init -q "$workspace/umbriel"
        git -C "$workspace/umbriel" fetch --depth=1 https://github.com/noctalia-dev/umbriel.git "$revision"
        git -C "$workspace/umbriel" checkout -q --detach FETCH_HEAD
        meson setup "$workspace/build" "$workspace/umbriel" --prefix "$runtime" --buildtype=release -Dtests=disabled -Dharness=disabled
        meson compile -C "$workspace/build" -j "${RICE_BUILD_JOBS:-2}"
        meson install -C "$workspace/build"
        prefix="$runtime"
        prepare_profile "$prefix"
    fi
fi

python3 "$root/install/umbriel-files.py" "$root" "$workspace" "$prefix"
printf '\nStart DarkShadow Umbriel from a TTY with:\n  %s\n' "$HOME/.local/bin/start-darkshadow-umbriel"
