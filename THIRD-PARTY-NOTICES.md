
# The Linux aarch64 build

Everything above is Xendroid+'s own notice, for its Android app. This Linux build is made by
[armcade-dev/xendroid-plus-linux](https://github.com/armcade-dev/xendroid-plus-linux): Xendroid+'s source at the tag of
the release, with the patches and `build.sh` of that repository at the same tag. The patches are under the AGPL-3.0, or
the license of the file they change.

It leaves out what only Android uses (the app, its fonts and libraries, libadrenotools, LLVM's libc++) and adds:

| Component | Source | License |
|---|---|---|
| wxWidgets | Vendored source, completed from 3.3.2 | `xenia/third_party/wxWidgets/docs/licence.txt` (wxWindows Library Licence 3.1) |
| SDL 3 (`libSDL3.so.0`) | Vendored source | `xenia/third_party/SDL3/LICENSE.txt` (zlib) |
| GTK 3 and the other shared libraries in `usr/lib` | Unmodified Ubuntu 22.04 packages, source at <https://packages.ubuntu.com/source/jammy/> | One file per package in `usr/share/doc` of the AppImage (GTK: LGPL-2.1-or-later) |
| AppImage runtime | AppImage/type2-runtime `20251108` | MIT |

The license texts are in the AppImage, under `usr/share/doc/xendroid-plus`, and in the release's `licenses.tar.gz`.
