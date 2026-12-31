# Xendroid+ for Linux

Unofficial Linux aarch64 AppImages of [Xendroid+](https://github.com/phforner0/Xendroid-Plus), built for
[Armcade](https://armcade.dev). Upstream is an Android app and does not support Linux.

**Report problems here, not upstream.**

## Why

Xendroid+ is a fork of [Xenia Edge](https://github.com/has207/xenia-edge) for Android, tuned for Adreno GPUs. On the
same handheld it runs some Xbox 360 games much faster than
[our builds of Xenia Edge](https://github.com/armcade-dev/xenia-edge-aarch64). Its core still has Xenia Edge's Linux
code, so it builds as a desktop app with a few patches. Only the core is built: none of the Android app's screens.

## Performance

Xendroid+ v0.6.0 against Xenia Edge 20261227.2 on an AYN Odin 3 (Adreno 830, Turnip from Mesa 26.3.1), 30 and 31
December 2026. Both draw at 1x with `TU_DEBUG=sysmem`, unless noted. Both games are locked at 30 fps.

| Game | Emulator | fps | GPU load | GPU clock |
|---|---|---|---|---|
| Forza Horizon 2 | Xenia Edge | 22.3 | 99 % | 1100 MHz |
| | Xenia Edge, `alu_round_toward_zero` off | 25.7 | 99 % | 1100 MHz |
| | **Xendroid+** | **30** | 43 % | about 1000 MHz |
| | Xendroid+, 16x anisotropic filtering and FXAA | 30 | 43 % | about 1000 MHz |
| Blur | Xenia Edge | 29.9 | 94 % | 1100 MHz |
| | **Xendroid+** | **30** | 42 % | about 900 MHz |
| | Xendroid+, 60 fps patch | 60 | 72 % | 1100 MHz |
| | Xendroid+, 60 fps patch, 16x anisotropic filtering and FXAA | 60 | 76 % | 1100 MHz |

The GPU also ran some 15 °C cooler at 30 fps. No run of Xendroid+ lost the GPU ("Graphics device lost").

**Where Xenia Edge spends the time.** In Forza Horizon 2 the GPU is the limit; the CPU is at 35 to 40 %. A Turnip trace
of one frame, which itself slows it from about 45 to 54 ms, shows:

| Work | GPU time |
|---|---|
| Main scene at 4x MSAA: 6 passes, 2902 draws, many repeated in each band of the screen | 15.5 ms |
| 343 passes of one draw or none: clears, EDRAM transfers, effects | 14.3 ms |
| 410 compute dispatches: resolves, texture loads | 9.8 ms |
| 61 other passes | 9.8 ms |
| 86 image copies | 3.6 ms |
| Buffer copies | 0.02 ms |

**What makes the difference.** The chip, the driver and `sysmem` are the same, so it is the emulator's own work.
Xendroid+ has about 15 changes on for this game: among others, it draws the bands at once, skips needless copies and
transfers, and simplifies shaders. It has none for Blur, so its general changes count too. We have not measured each
one's share.

**What did not close the gap in Xenia Edge**, in the same scene:

- `alu_round_toward_zero` off saves about 6 ms of GPU a frame, the most of any setting. It may break other games.
- `occlusion_query = "fast"`, `IR3_SHADER_DEBUG=noearlypreamble` and `TU_DEBUG=sysmem`: 1 fps at most, which may be
  noise. `sysmem` is worth it for stability: without it, the GPU hung in half the starts of one round.
- `vulkan_precise_interpolation` off: nothing.
- Loading textures without the copy in between (a patch of ours, not published): about 1 ms.
- Sharing memory between CPU and GPU: not tried, as buffer copies cost almost nothing here.

**How it was measured.** MangoHud logs of 15 to 20 s from a fresh start, the car parked at the start of the first race;
Blur with Xendroid+ also while driving, with the same result. Most cases have one or two runs, of two games on one
device: other games may differ, and long sessions are untested. At 60 fps some frames reach the screen late: gamescope
counted 52 to 59 fps while the game delivered 60.

## How it works

[`build.sh`](build.sh) takes an upstream tag, applies `patches/`, compiles the shaders and the core, and packages
`xendroid_plus_<version>_linux_aarch64.AppImage`. What upstream's repository lacks (some folders of wxWidgets, the
shader tools, the AppImage tools) is pinned there by commit or checksum. The game database upstream embeds is the
latest one at build time.

| Patch | Why |
|---|---|
| `0001-linux-build` | Compile and link on Linux, with the frame generators the Android project adds |
| `0002-turnip-on-linux` | Upstream detects Turnip and sets its debug flags only on Android |
| `0003-about-unofficial-build` | The About dialog says whose build this is and where its source is |

[`build.yml`](.github/workflows/build.yml) runs it on an arm64 runner for upstream's latest stable version (no
previews), or the one given, and keeps the AppImage as an artifact of the run. Every day it looks for a new version
upstream, builds it and releases it here under the same tag, without a test on a device. A patch that no longer applies
fails the build: nothing is released until it is fixed. To build a version again: Actions → Build → Run workflow, with
`publish` to replace its release.

The AppImages need glibc 2.35, GCC 13's libstdc++ and an ARMv8.2-A CPU (Snapdragon 845 and later, RK3588): as our Xenia
Edge builds, they take libstdc++, X11 and the Vulkan driver from the system.

## Building

```bash
./build.sh v0.6.0   # the AppImage ends in release/
```

On an x86_64 PC it cross-compiles in Docker, and needs `qemu-user-static` with binfmt for the packaging. `JOBS` limits
the CPUs. `work/` keeps the downloads and objects for the next build, about 6 GB.

To change a patch, commit on top of the upstream tag with the others applied and export it with `git format-patch`.

## License

This repository is under the [AGPL-3.0](LICENSE), as Xendroid+. The AppImages also hold code under the GPL-3.0 and other
licenses: each release ships the [notices](THIRD-PARTY-NOTICES.md) and the license texts. A release's source is
upstream's tag of the same name with the patches and `build.sh` at this repository's tag.
