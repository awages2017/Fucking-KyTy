#!/usr/bin/env bash
# Build KytyPS5 (launcher + emulator) on CachyOS / Arch Linux.
# Usage: scripts/cachyos/build.sh [--no-deps] [--debug]
set -euo pipefail
cd "$(dirname "$0")/../.."

install_deps=1
build_type=Release
for arg in "$@"; do
	case "$arg" in
		--no-deps) install_deps=0 ;;
		--debug) build_type=RelWithDebInfo ;;
		*) echo "unknown option: $arg" >&2; exit 2 ;;
	esac
done

if [ "$install_deps" = 1 ]; then
	sudo pacman -S --needed --noconfirm \
		base-devel git cmake ninja clang lld llvm glslang python pkgconf \
		mesa libx11 libxcursor libxext libxfixes libxi libxrandr libxss libxtst libxkbcommon \
		alsa-lib libpulse systemd-libs dbus wayland wayland-protocols \
		qt6-base vulkan-icd-loader vulkan-headers vulkan-tools
fi

git submodule update --init --recursive

cmake -S . -B _Build/linux -G Ninja -DCMAKE_BUILD_TYPE="$build_type" \
	-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ 2>&1 | tee _Build/configure.log

# Without these SDL3 backends there is no audio or gamepad hotplug.
for feature in SDL_PULSEAUDIO SDL_WAYLAND SDL_X11 SDL_LIBUDEV; do
	grep -qE "^--   ${feature} +\(Wanted: ON\): ON" _Build/configure.log ||
		echo "WARNING: ${feature} is not enabled; check the dev packages above" >&2
done

cmake --build _Build/linux --target launcher --parallel
cmake --install _Build/linux --prefix _Build/linux/install

echo
echo "Built: _Build/linux/install/kyty_launcher and kyty_emulator"
echo "GTA VI community patch (optional): mkdir -p _Build/linux/install/_Patches && cp patches/PPSA38500.json _Build/linux/install/_Patches/"
