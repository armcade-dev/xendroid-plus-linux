# Xendroid+ for Linux

Unofficial Linux aarch64 AppImages of [Xendroid+](https://github.com/phforner0/Xendroid-Plus), built for
[Armcade](https://armcade.dev). Upstream is an Android app and does not support Linux.

**Report problems here, not upstream.**

## Why

Xendroid+ is a fork of [Xenia Edge](https://github.com/has207/xenia-edge) for Android, tuned for Adreno GPUs. On the
same handheld it runs some Xbox 360 games much faster than
[our builds of Xenia Edge](https://github.com/armcade-dev/xenia-edge-aarch64). Its core still has Xenia Edge's Linux
code, so it builds as a desktop app with a few patches. Only the core is built: none of the Android app's screens.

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
