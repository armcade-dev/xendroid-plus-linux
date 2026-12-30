# Cross-compiles for aarch64 with the CI's toolchain and glibc floor (jammy, clang 21, GCC 14's libstdc++)
FROM ubuntu:22.04
RUN dpkg --add-architecture arm64 \
 && sed -i 's/^deb /deb [arch=amd64] /' /etc/apt/sources.list \
 && for s in jammy jammy-updates jammy-security; do echo "deb [arch=arm64] http://ports.ubuntu.com/ubuntu-ports $s main universe"; done > /etc/apt/sources.list.d/arm64.list \
 && apt-get update && apt-get install -y --no-install-recommends ca-certificates wget gnupg
COPY keys/ /etc/apt/trusted.gpg.d/
RUN echo "deb [arch=amd64,arm64] http://apt.llvm.org/jammy/ llvm-toolchain-jammy-21 main" > /etc/apt/sources.list.d/llvm.list \
 && echo "deb [arch=amd64,arm64] https://ppa.launchpadcontent.net/ubuntu-toolchain-r/test/ubuntu jammy main" > /etc/apt/sources.list.d/gcc.list \
 && apt-get update && apt-get install -y --no-install-recommends clang-21 lld-21 llvm-21 g++-14 ninja-build make cmake python3 git pkg-config file \
 && apt-get install -y --no-install-recommends libstdc++-14-dev:arm64 libc6-dev:arm64 libgtk-3-dev:arm64 libx11-xcb-dev:arm64 \
    libfontconfig1-dev:arm64 libxtst-dev:arm64 libasound2-dev:arm64 libpulse-dev:arm64 libudev-dev:arm64 libdbus-1-dev:arm64 \
    libcurl4-openssl-dev:arm64 libx11-dev:arm64 libxext-dev:arm64 libxrandr-dev:arm64 libxinerama-dev:arm64 libxcursor-dev:arm64 \
    libxi-dev:arm64 libxss-dev:arm64 libxkbcommon-dev:arm64 libxfixes-dev:arm64 liblz4-dev:arm64
# linuxdeploy finds the libraries to bundle with ldd, and the host's only reads its own architecture.
RUN printf '%s\n' '#!/bin/sh' 'LD_TRACE_LOADED_OBJECTS=1 exec /lib/ld-linux-aarch64.so.1 "$1"' > /usr/local/bin/ldd \
 && chmod +x /usr/local/bin/ldd
