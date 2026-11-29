# Fucking-KyTy: KytyPS5 fork for GTA VI on CachyOS

Context for any Claude Code session working in this repo. Read this first.

## Goal

Get **Grand Theft Auto VI (PPSA38500, game version 01.002.001)** booting and playable on the
owner's **CachyOS** PC, using their own legally dumped copy. Work from real logs captured on that
PC, not guesses.

## What this fork is

- Upstream: https://github.com/KytyPS5/KytyPS5 (GPL-2.0, PS5 translation layer). Git remote `upstream`.
- Fork: https://github.com/awages2017/Fucking-KyTy. Working branch `claude/focused-newton-k1t3cy`.
- Base: upstream `main` at `61db2f88` (2026-11-26, same commit as the official
  `KytyPS5-2026-11-26-61db2f8` release), plus the cherry-picked upstream PRs listed below.

## Upstream PRs merged into this fork

Every merged PR was reviewed by hand for malware. None of them adds network calls, process
launching, downloads, binaries or obfuscated data. Original authors are kept in the commit
history (`cherry-pick -x`).

| PR | What it does | Why it's here |
|----|-------------|---------------|
| #2568 | Stub `sceVideoOutSetGlobalBlendSpace` (NID `pA8xxaySl7A`) | GTA VI calls this right before its splash-screen crash. Hash-verified. |
| #2501 | Track GPU-selected buffer stores through a bounded descriptor table | Fixes GTA V's `ResourceTracking.cpp:653` compute crash. GTA VI hits the same error (hash `0xf0ff5e4576313e72`). The PR's raised row cap (`MaxIndirectScalarTableRows`) was **dropped**: it broke two upstream cap tests, and main now handles oversized buffer tables with its selector path. The scalar-table store fallback, OOB normalization and scan cache are kept. If GTA VI still fails with `candidate count rows=... limit=65536`, look here. |
| #2599 | Lower guest CLZERO to streaming stores on CPUs without it | GTA VI traps clzero on Intel. Fewer traps means less stall, and stalls likely trip the guest watchdog. |
| #2395 | Retry guest accesses while a mapping is briefly replaced | Fixes GTA V's RAGE "HDD Streamer" crash. Conflict: main already replaces Linux direct mappings atomically, so the guard only wraps the remaining `ReplaceFixedRangeWithReserved` path. |
| #2394 | Honour PS5 0x10 DCC register clears | Fixes GTA V black smoke (RAGE). |
| #2551 | Release idle images when a new image can't be allocated | Avoids the "failed to create image" exit when VRAM is full (huge game). |
| #2358 | Read BDA pages past the page table as missing | Shader memory correctness. GTA VI uses BDA. |
| #2396 | Don't abort on an SDL gamepad remap | Emulator used to exit when a controller was remapped. |
| #2500 | DualSense Bluetooth audio buffer 48 → 96 | Fixes controller speaker stutter in GTA V. |

PRs deliberately **not** merged:
- **#2469**: 196k lines, ships a binary `pgo/gtav.profdata`, and changes CI to download and run an LLVM installer. Unreviewable.
- **#2430, #1691**: bundled binary assets, cosmetic only.

The other ~230 open upstream PRs were scanned automatically (no malware hits) but not merged.
Candidates to try if GTA VI hits related problems:
- #2615: drain GPU commands in FlipQueue. Faster loading, and may help the watchdog.
- #2614: material-key waterfalls in graphics shaders. Resource-tracking errors in graphics stages.
- #2590: GPU-selected calls through function tables.
- #2567: compute groups over the host invocation limit.
- #2534: materialize GPU-written images on CPU faults.

## Known GTA VI state upstream (as of 2026-11-29)

From upstream issues #2557, #2560, #2564, #2570, #2571, #2573, #2587, #2597, #2600, #2601, #2604:

1. Boots and shows the setup/brightness screens. Then it crashes or goes to a black screen at 0 FPS once loading starts.
2. **Unresolved `pA8xxaySl7A` (VideoOut).** Fixed here by #2568.
3. **Guest intentional abort:** `mov dword ptr [0x0], 0x4d8bd421` at `eboot.bin+0x8BD3A40`, plus a second one at
   `+0x847C55A`. It looks like a watchdog/timeout. Reports say it stops happening once the shader cache is warm
   (#2597: run several times with the shader cache on). It was seen on both Intel and AMD CPUs.
   - A community bypass patch from #2604 is in `patches/PPSA38500.json`. It's for game v01.002.001 only and
     unverified by us. Copy it to `_Patches/PPSA38500.json` next to the launcher to use it.
4. **Shader recompiler exit:** `ResourceTracking.cpp:653`, compute hash `0xf0ff5e4576313e72`, "buffer descriptor is
   not a valid runtime value". It's the same class as GTA V's `0xe777d90ed493bd6c`, which #2501 fixes.
   **Unconfirmed for GTA VI until it's tested on the PC.**
5. **Launcher doesn't list the game** (#2601). Workaround: `kyty_emulator --game "<dump dir>"`. Not investigated yet.
6. Arch Linux + RX 6800 XT report (#2570): after accepting the TOS, audio starts, then black screen, hang and crash. Its log is at
   https://github.com/user-attachments/files/35484139/output_log.txt (not read yet).
7. The extracted dump is about **540 GB**. It needs a fast NVMe drive.

Settings other testers used (#2604): Intel CPU compatibility, PS5 TSC rate, SysV red zone protection,
readback + tiled readback, occlusion queries, cache shaders, relaxed shader float math.

## Building on CachyOS

```bash
./scripts/cachyos/build.sh          # installs deps with pacman, builds launcher + emulator
./_Build/linux/install/kyty_launcher
# or, directly, with a log:
./scripts/cachyos/run-gta6.sh "/path/to/PPSA38500-dump"
```

Toolchain notes: upstream CI uses clang 23. Clang 18 also builds it. Verified in the cloud container with all merged PRs: `kyty_emulator` builds and all 16
upstream Linux CI test suites pass. Qt **6.8+** is required for the launcher. CachyOS's `qt6-base` is new enough.

## Next steps (on the PC)

1. Clone, check out this branch, run `scripts/cachyos/build.sh`.
2. Run GTA VI with `scripts/cachyos/run-gta6.sh`. It writes the log to `logs/`.
3. Read the log. Look for the first `Unresolved import stub called`, `--- Error ---`, or
   `Guest fault context`. Fix one blocker at a time, rebuild, rerun.
4. If the `0x4d8bd421` abort shows up, first try warming the shader cache (run several times). Then try the patch.
5. Collect the GPU, CPU, driver (`vulkaninfo --summary`) and Mesa version for every bug.

## Working rules

- Only the owner's own dumped game files. Never download games, firmware or system software.
- Keep each fix focused and name the game in the commit message (upstream's style), so it can go upstream later.
- Review every third-party PR or patch for malware before merging it (network, exec, downloads, blobs, CI changes).
- Format with clang-format (`.pre-commit-config.yaml`).
