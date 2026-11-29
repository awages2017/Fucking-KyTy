#!/usr/bin/env bash
# Run a game dump directly with the emulator and keep a timestamped log.
# Usage: scripts/cachyos/run-gta6.sh /path/to/PPSA38500-dump [extra kyty_emulator args...]
set -uo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
install="$repo/_Build/linux/install"
game="${1:?usage: $0 /path/to/game-dump [extra args]}"
shift

[ -f "$game/eboot.bin" ] || { echo "no eboot.bin in $game" >&2; exit 1; }
[ -x "$install/kyty_emulator" ] || { echo "build first: scripts/cachyos/build.sh" >&2; exit 1; }

mkdir -p "$repo/logs"
log="$repo/logs/gta6-$(date +%Y%m%d-%H%M%S).log"
{
	echo "== $(date -Is)  commit $(git -C "$repo" rev-parse --short HEAD)"
	uname -r
	grep -m1 'model name' /proc/cpuinfo
	vulkaninfo --summary 2>/dev/null | grep -E 'deviceName|driverName|driverInfo|apiVersion' | head -8
} > "$log"

cd "$install"   # the emulator writes _PipelineCache and _Patches relative to here
echo "Logging to $log"
./kyty_emulator --game "$game" "$@" 2>&1 | tee -a "$log"
status=${PIPESTATUS[0]}
echo "== exit $status" | tee -a "$log"
exit "$status"
