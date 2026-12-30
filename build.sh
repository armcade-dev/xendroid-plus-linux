#!/bin/bash
# Builds an upstream tag of Xendroid+ as a Linux aarch64 AppImage, in release/.
#
# usage: [WORK=work] [RELEASE=release] [JOBS=n] [MARCH=...] [UPSTREAM_URL=...] ./build.sh <tag>
#
# On aarch64 (the CI) it builds natively, with the packages the workflow installs. Elsewhere it cross-compiles in
# docker/'s image; packaging then runs aarch64 tools, so the host needs qemu-user with binfmt.
set -euo pipefail

TAG=${1:?usage: build.sh <upstream tag>}
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WORK=$(realpath -m "${WORK:-$REPO/work}")
RELEASE=$(realpath -m "${RELEASE:-$REPO/release}")
JOBS=${JOBS:-$(nproc)}
# ARMv8.2-A: every handheld able to run Xbox 360 games has it. The JIT picks its own instructions at run time.
MARCH=${MARCH:-armv8.2-a+rcpc+dotprod+fp16}
UPSTREAM_URL=${UPSTREAM_URL:-https://github.com/phforner0/Xendroid-Plus}

# What upstream's tree does not hold. Commits, so git checks the content.
# wxWidgets 3.3.2: upstream's .gitignore drops its build/ and private/ folders from the vendored copy.
WX_COMMIT=db1005db3dea2c37a46fb455a9a02e37aa360751
GLSLANG_COMMIT=d1af4663be4afac702c852479b233a93272165b9       # 16.7.0
SPIRV_TOOLS_COMMIT=340b4c41f92610d914abbf3754ba2354856a580f   # v2026.5
SPIRV_HEADERS_COMMIT=fb1379425b16e58dcbdda7be0f8604a7f5cdce78 # in SPIRV-Tools' DEPS
LINUXDEPLOY_URL=https://github.com/linuxdeploy/linuxdeploy/releases/download/1-alpha-20251107-1/linuxdeploy-aarch64.AppImage
LINUXDEPLOY_SHA256=620095110d693282b8ebeb244a95b5e911cf8f65f76c88b4b47d16ae6346fcff
RUNTIME_URL=https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-aarch64
RUNTIME_SHA256=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444

mkdir -p "$WORK" "$RELEASE"

if [ "$(uname -m)" != aarch64 ] && [ -z "${IN_CROSS_IMAGE:-}" ]; then
  docker build -t xendroid-plus-cross "$REPO/docker"
  mounts=(-v "$REPO:$REPO:ro" -v "$WORK:$WORK" -v "$RELEASE:$RELEASE")
  if [ -d "$UPSTREAM_URL" ]; then
    mounts+=(-v "$UPSTREAM_URL:$UPSTREAM_URL:ro")
  fi
  # Files made there must be the user's: rootless Docker already maps its root to them.
  user=(--user "$(id -u):$(id -g)")
  if [[ $(docker info --format '{{.SecurityOptions}}') == *name=rootless* ]]; then
    user=()
  fi
  exec docker run --rm --init --cpus "$JOBS" "${user[@]}" "${mounts[@]}" \
    -e IN_CROSS_IMAGE=1 -e HOME=/tmp -e WORK="$WORK" -e RELEASE="$RELEASE" -e JOBS="$JOBS" -e MARCH="$MARCH" \
    -e UPSTREAM_URL="$UPSTREAM_URL" xendroid-plus-cross "$REPO/build.sh" "$TAG"
fi

SRC=$WORK/src
CPP=$SRC/emulator-core/src/main/cpp
XENIA=$CPP/xenia

step() { echo "==> $*"; }

# checkout <dir> <url> <commit or ref> [branch]: that revision alone, with no local changes. Ignored files (build
# outputs) stay, for a faster second build.
checkout() {
  git init -q "$1"
  git -C "$1" fetch -q --depth 1 --no-tags "$2" "$3"
  git -C "$1" checkout -qf ${4:+-B "$4"} FETCH_HEAD
  git -C "$1" clean -fdq
}

# download <url> <sha256> <file>
download() {
  if ! echo "$2  $3" | sha256sum --check --status 2>/dev/null; then
    wget -q "$1" -O "$3"
    echo "$2  $3" | sha256sum --check --quiet
  fi
}

step "Source: $TAG"
# A branch named as the tag, which upstream's CMake takes as the version to show.
checkout "$SRC" "$UPSTREAM_URL" "refs/tags/$TAG" "$TAG"
for patch in "$REPO"/patches/*.patch; do
  echo "Applying $(basename "$patch")"
  git -C "$SRC" apply "$patch"
done
checkout "$WORK/wxWidgets" https://github.com/wxWidgets/wxWidgets "$WX_COMMIT"
git -C "$WORK/wxWidgets" archive FETCH_HEAD | tar -x --skip-old-files -C "$XENIA/third_party/wxWidgets"
(cd "$XENIA" && python3 xenia-build.py fetchdata)

step "Shader tools"
checkout "$WORK/glslang" https://github.com/KhronosGroup/glslang "$GLSLANG_COMMIT"
checkout "$WORK/SPIRV-Tools" https://github.com/KhronosGroup/SPIRV-Tools "$SPIRV_TOOLS_COMMIT"
checkout "$WORK/SPIRV-Headers" https://github.com/KhronosGroup/SPIRV-Headers "$SPIRV_HEADERS_COMMIT"
host_cmake=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=clang-21 -DCMAKE_CXX_COMPILER=clang++-21)
cmake -S "$WORK/glslang" -B "$WORK/glslang/build" "${host_cmake[@]}" \
  -DENABLE_OPT=OFF -DGLSLANG_TESTS=OFF > "$WORK/glslang.log"
cmake --build "$WORK/glslang/build" -j "$JOBS" --target glslang-standalone >> "$WORK/glslang.log"
cmake -S "$WORK/SPIRV-Tools" -B "$WORK/SPIRV-Tools/build" "${host_cmake[@]}" \
  -DSPIRV-Headers_SOURCE_DIR="$WORK/SPIRV-Headers" -DSPIRV_SKIP_TESTS=ON > "$WORK/spirv-tools.log"
cmake --build "$WORK/SPIRV-Tools/build" -j "$JOBS" --target spirv-opt spirv-dis >> "$WORK/spirv-tools.log"
mkdir -p "$WORK/bin"
ln -sf "$WORK/glslang/build/StandAlone/glslang" "$WORK/bin/glslangValidator"
ln -sf "$WORK/SPIRV-Tools/build/tools/spirv-opt" "$WORK/SPIRV-Tools/build/tools/spirv-dis" "$WORK/bin/"
export PATH="$WORK/bin:$PATH"
unset VULKAN_SDK

step "Shaders"
python3 "$REPO/tools/gen_shaders.py" "$XENIA/tools/build/gen_android_spirv.py" "$JOBS" \
  "$XENIA/src/xenia/gpu/shaders" "$XENIA/src/xenia/ui/shaders"

step "Build"
# Without the build machine's paths in the binary (__FILE__ in asserts).
flags="-march=$MARCH -ffile-prefix-map=$SRC/="
export CC=clang-21 CXX=clang++-21 CFLAGS="$flags" CXXFLAGS="$flags"
if [ -n "${IN_CROSS_IMAGE:-}" ]; then
  # In the environment, for the CMake projects this one configures on its own too.
  export CMAKE_TOOLCHAIN_FILE="$REPO/docker/aarch64.cmake"
  export PKG_CONFIG_LIBDIR=/usr/lib/aarch64-linux-gnu/pkgconfig:/usr/share/pkgconfig
fi
cmake -S "$XENIA" -B "$XENIA/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DXENIA_PREBUILT_SPIRV=ON
cmake --build "$XENIA/build" -j "$JOBS" --target xenia-app

step "Package"
binary=$XENIA/build/bin/Linux/xenia_edge
if [[ $(file "$binary") != *"ARM aarch64"* ]]; then
  echo "$binary is not an aarch64 executable: $(file "$binary")" >&2
  exit 1
fi
download "$LINUXDEPLOY_URL" "$LINUXDEPLOY_SHA256" "$WORK/linuxdeploy.AppImage"
download "$RUNTIME_URL" "$RUNTIME_SHA256" "$WORK/runtime-aarch64"
stage=$(mktemp -d "$WORK/package.XXXXXX")
cd "$stage"
# Unpacked instead of mounted: the machine may lack FUSE. Without the AppImage mark (3 bytes in the ELF header), which
# keeps binfmt from recognising it as an aarch64 executable.
cp "$WORK/linuxdeploy.AppImage" linuxdeploy
printf '\0\0\0' | dd of=linuxdeploy bs=1 seek=8 conv=notrunc status=none
chmod +x linuxdeploy
./linuxdeploy --appimage-extract > /dev/null

for size in 16 32 48 64 128 256 512 1024; do
  icons=AppDir/usr/share/icons/hicolor/${size}x${size}/apps
  mkdir -p "$icons"
  cp "$XENIA/assets/icon/$size.png" "$icons/xenia_edge.png"
done

# Every license text in the compiled tree, under its path there, as THIRD-PARTY-NOTICES.md names them.
notices=AppDir/usr/share/doc/xendroid-plus
mkdir -p "$notices/licenses"
cp "$SRC/LICENSE" "$notices/"
cat "$SRC/THIRD-PARTY-NOTICES.md" "$REPO/THIRD-PARTY-NOTICES.md" > "$notices/THIRD-PARTY-NOTICES.md"
(cd "$CPP" && find . -path ./xenia/build -prune -o -type f \
  \( -iname 'license*' -o -iname 'licence*' -o -iname 'copying*' -o -iname 'notice*' -o -iname 'third-party*' \) \
  -print0 | xargs -0 cp --parents -t "$stage/$notices/licenses")

version=${TAG#v}
sed 's/^Name=.*/Name=Xendroid+/' "$XENIA/assets/xenia_edge.desktop" > xenia_edge.desktop
export LINUXDEPLOY_OUTPUT_VERSION=$version LDAI_RUNTIME_FILE=$WORK/runtime-aarch64
export LDAI_OUTPUT=xendroid_plus_${version}_linux_aarch64.AppImage
squashfs-root/AppRun --appdir AppDir --executable "$binary" --desktop-file xenia_edge.desktop \
  --icon-file "$XENIA/assets/icon/256.png"
# linuxdeploy misses the copyright of the libraries dpkg lists under /lib.
for lib in AppDir/usr/lib/*; do
  package=$(dpkg-query -S "*/$(basename "$lib")" 2> /dev/null | head -n1 | cut -d: -f1) || true
  if [ -n "$package" ]; then
    mkdir -p "AppDir/usr/share/doc/$package"
    cp "/usr/share/doc/$package/copyright" "AppDir/usr/share/doc/$package/"
  fi
done
squashfs-root/AppRun --appdir AppDir --output appimage

mv "$LDAI_OUTPUT" "$RELEASE/"
cp "$notices/LICENSE" "$notices/THIRD-PARTY-NOTICES.md" "$RELEASE/"
tar -C "$notices" --sort=name --owner=0 --group=0 --numeric-owner -czf "$RELEASE/licenses.tar.gz" licenses
ls -l "$RELEASE"
