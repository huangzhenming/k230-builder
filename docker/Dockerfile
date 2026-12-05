# K230 Docker Image (Single Image - TC1..TC8 downloadable toolchains)
#
# Design: Single image, users control which toolchains to download at runtime
# via `k230 download-toolchains <name ..>`.
#
# Toolchains:
#   TC1: Xuantie-900-gcc-linux-5.10.4-glibc-x86_64-V2.6.0 (RTOS U-Boot/OpenSBI)
#   TC2: Xuantie-900-gcc-linux-6.6.0-glibc-x86_64-V3.0.2 (Linux SDK main)
#   TC3: riscv64-linux-musleabi (RTOS RT-Smart)
#   TC4: riscv64ilp32-elf (Linux ILP32 kernel)
#   TC5: xPack riscv-none-elf GCC 14.3 (NuttX, default)
#   TC6: XuanTie LLVM V2.4.0 / TC7: xPack GCC 15.2 / TC8: xPack GCC 13.2 (download only)
#
# Build:
#   docker build -t k230-builder:latest -f docker/Dockerfile .
#
# Run:
#   docker run --rm -it -v k230_toolchains:/opt/toolchains k230-builder:latest bash

# Base image is PINNED BY DIGEST, not the floating `ubuntu:22.04` tag. Canonical
# republishes 22.04 every few weeks; each re-point changes the base layer, which
# invalidates the cache for EVERY layer below and makes `k230 pull` re-fetch the
# whole ~600 MB image even when only a script changed (v0.4.1 -> v0.4.2 did
# exactly that). Bump this deliberately, and only together with a release that
# is allowed to cost users a full download.
#   sha256:076e7bf8... = ubuntu:jammy-20261020 (the base of v0.4.2)
FROM ubuntu:22.04@sha256:076e7bf82319619f28dd0aa9c02ab34b055ad37100395b4f49a2ffba04fb5e11

# NOTE: which toolchains get provisioned is decided at RUNTIME, by explicitly
# running `k230 download-toolchains <TC1..TC6|linux|rtos|nuttx|...>` — NOT
# baked in here.

ENV DEBIAN_FRONTEND=noninteractive

# Install packages based on official kendryte Dockerfile
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    git \
    openssh-client \
    wget \
    curl \
    python3 \
    python3-pip \
    python-is-python3 \
    python3-venv \
    python3-dev \
    ninja-build \
    bzip2 \
    gzip \
    gosu \
    # Core build tools (from kendryte)
    make \
    patch \
    perl \
    tar \
    cpio \
    unzip \
    rsync \
    file \
    bc \
    findutils \
    sed \
    binutils \
    diffutils \
    bash \
    # Libraries
    libncurses-dev \
    libssl-dev \
    # Parser generators
    bison \
    flex \
    # Extra utilities
    gawk \
    bash-completion \
    parted \
    scons \
    # .NET dependency (SDK itself installed via dotnet-install.sh below) +
    # uuid headers required by the nncase host GNNE simulator build
    libicu-dev \
    uuid-dev \
    # Docker CLI (mount /var/run/docker.sock at runtime)
    docker.io \
    # genimage dependencies
    libconfuse-dev \
    libffi-dev \
    pkg-config \
    xz-utils \
    # NuttX SDK build deps (Kconfig/ROMFS/device-tree/gperf/xxd)
    genromfs \
    device-tree-compiler \
    gperf \
    xxd \
    && rm -rf /var/lib/apt/lists/*

# Install Python packages for K230 SDK
#  - west: NuttX SDK entry point (CMake build)
#  - gmssl/pycryptodome: K230 image signing (west image)
#  - conan: nncase C++ dependency manager (pinned to the version nncase v2.11 uses)
#  - openpyxl: NuttX SDK k230/bsp/tools/gen_fpioa.py (regenerates the FPIOA pin
#    table from the vendor pinout .xlsx)
#  - pillow: NuttX SDK k230/bsp/tools/raw10_to_png.py (decodes RAW10 camera
#    captures for ISP debugging)
RUN pip3 install --no-cache-dir \
    west \
    gmssl \
    pycryptodome \
    jsonschema \
    jinja2 \
    conan==2.6.0 \
    numpy \
    openpyxl \
    pillow \
    build \
    cibuildwheel

# kconfiglib (NuttX's Kconfig frontend) ships flat top-level modules
# (menuconfig.py, olddefconfig.py, ...) that, if installed into the global
# site-packages, collide with other SDKs' own same-named modules — e.g. the
# RTOS/RT-Smart SDK's `rt-thread/tools/menuconfig.py` (imported via `from
# menuconfig import mk_rtconfig`). Since RT-Thread appends rather than
# prepends its tools/ dir to sys.path, the global kconfiglib module would
# win that import and break the RTOS build. Isolate kconfiglib in its own
# venv, and symlink only its console scripts (not its python3/pip, which
# would otherwise shadow the system python3 on PATH) into /usr/local/bin —
# that's all NuttX's build needs, since it locates them via `command -v
# menuconfig`. The venv's site-packages never appears in any other build's
# sys.path.
RUN python3 -m venv /opt/kconfiglib-venv && \
    /opt/kconfiglib-venv/bin/pip install --no-cache-dir kconfiglib && \
    for tool in menuconfig guiconfig oldconfig olddefconfig alldefconfig \
                allnoconfig allyesconfig allmodconfig defconfig genconfig \
                listnewconfig savedefconfig setconfig; do \
        ln -s "/opt/kconfiglib-venv/bin/$tool" "/usr/local/bin/$tool"; \
    done

# Install repo tool from Google
RUN mkdir -p /opt/repo && \
    curl -s https://storage.googleapis.com/git-repo-downloads/repo > /opt/repo/repo && \
    chmod +x /opt/repo/repo && \
    mv /opt/repo/repo /usr/local/bin/

# Install genimage (required for building K230 images)
RUN wget -q https://github.com/pengutronix/genimage/releases/download/v16/genimage-16.tar.xz -O /tmp/genimage.tar.xz && \
    cd /tmp && tar -xf genimage.tar.xz && \
    cd genimage-16 && \
    ./configure && make -j$(nproc) && make install && \
    cd / && rm -rf /tmp/genimage*

# .NET SDK 7.0.302 — matches nncase v2.11 CI; required to build the nncase C#
# compiler (dotnet build/restore). The SDK bundles the runtime, so no separate
# dotnet-runtime package is needed.
RUN curl -fsSL https://dot.net/v1/dotnet-install.sh -o /tmp/dotnet-install.sh && \
    bash /tmp/dotnet-install.sh --version 7.0.302 --install-dir /opt/dotnet && \
    rm -f /tmp/dotnet-install.sh
ENV DOTNET_ROOT=/opt/dotnet
ENV PATH=/opt/dotnet:${PATH}
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1 \
    DOTNET_NUGET_SIGNATURE_VERIFICATION=false

# Newer CMake for nncase: conan 2.6 emits CMakePresets requiring cmake >= 3.25,
# but the apt cmake (3.22) is what the K230 SDK builds use and expect. To avoid
# changing SDK behavior we install a modern cmake side-by-side at /opt/cmake and
# leave it OFF the default PATH; the `nncase` CLI prepends /opt/cmake/bin itself.
RUN curl -fsSL https://github.com/Kitware/CMake/releases/download/v3.31.6/cmake-3.31.6-linux-x86_64.tar.gz -o /tmp/cmake.tar.gz && \
    mkdir -p /opt/cmake && tar -xzf /tmp/cmake.tar.gz -C /opt/cmake --strip-components=1 && \
    rm -f /tmp/cmake.tar.gz && \
    /opt/cmake/bin/cmake --version

# nncase build caches (conan packages + NuGet packages) live inside the
# persistent /opt/toolchains volume, so third-party deps download once and are
# reused across container runs (which are --rm and otherwise lose the caches).
ENV CONAN_HOME=/opt/toolchains/.conan2
ENV NUGET_PACKAGES=/opt/toolchains/.nuget

# Toolchain paths (SDK compatible)
# Create symlink for SDK compatibility (/opt/toolchain -> /opt/toolchains)
RUN ln -sf /opt/toolchains /opt/toolchain
ENV SDK_TOOLCHAIN_DIR=/opt/toolchain
ENV K230_TOOLCHAIN_ROOT=/opt/toolchains

# Create mount points
RUN mkdir -p /opt/toolchains

VOLUME ["/opt/toolchains"]

# Additional apt packages, deliberately kept in their OWN layer instead of being
# folded into the big apt block at the top of this file.
#
# That top block is an 835 MB layer, and the layers after it (pip 116 MB, .NET
# 560 MB, cmake 183 MB) are not byte-reproducible — pip resolves newer point
# releases, dotnet-install.sh and the cmake tarball land with fresh mtimes. So
# editing the top block does not just invalidate its own 835 MB: everything
# downstream gets rebuilt with new blob digests too, and `k230 pull` re-fetches
# the entire ~612 MB compressed image for what may be a one-word change.
# Appending here instead leaves every heavy layer's digest untouched, so an
# existing user downloads only this layer's few MB.
#
# Keep this layer LAST among the RUNs but BEFORE the COPY scripts/ block: the
# scripts churn far more often than the package list, and putting the apt layer
# after them would make every script edit invalidate it again.
#
# The filesystem tools below back the handlers of the genimage built above.  Note
# that the newer west-based SDK does NOT need them: its tools/genimage_py and
# tools/image_tools bundle their own mkdosfs/mcopy/mmd/mkuffs/mkimage and prefer
# that bin/ dir over PATH (see get_tool_path() in tools/genimage_py/common.py).
# These are for the genimage C binary, which resolves everything from PATH.
# e2fsprogs (mke2fs/e2fsck/tune2fs), cpio and dtc are already in the image.
#
#   dosfstools: mkdosfs/mkfs.vfat/fsck.vfat — genimage's vfat handler shells out
#               to mkdosfs to create the K230 boot partition.
#   mtools:     mcopy/mmd — REQUIRED TOGETHER WITH dosfstools.  mkdosfs only
#               creates an empty filesystem; genimage then populates it with
#               `MTOOLS_SKIP_CHECK=1 mcopy -sp -i <img> ...`.  Without mtools the
#               vfat handler dies at that step ("mcopy: not found" -> "failed to
#               generate <img>.vfat"), so dosfstools alone is not enough.
#   squashfs-tools, genext2fs: genimage's squashfs and ext2/3/4 handlers.
#   mtd-utils, f2fs-tools: mkfs.jffs2/mkfs.ubifs/ubinize and mkfs.f2fs, for raw
#               NOR/NAND and f2fs targets.
#   u-boot-tools: mkimage, for assembling/inspecting U-Boot image headers by hand
#               (the SDKs build or bundle their own, this is for interactive use).
#   zstd, lz4:  kernel image compression (CONFIG_KERNEL_ZSTD/LZ4) and unpacking
#               vendor archives.
#   bear:       wraps a build to emit compile_commands.json, so clangd/IDEs can
#               index the SDK sources (`bear -- make ...`).
RUN apt-get update && apt-get install -y --no-install-recommends \
    dosfstools \
    mtools \
    squashfs-tools \
    genext2fs \
    mtd-utils \
    f2fs-tools \
    u-boot-tools \
    zstd \
    lz4 \
    bear \
    && rm -rf /var/lib/apt/lists/*

# Additions since v0.4.2, in their OWN layer for the same reason as the block
# above: every layer above this line stays byte-identical to v0.4.2, so an
# existing user pulls only this one small layer. New packages go into a NEW
# trailing RUN like this one — never into the apt/pip blocks above.
#   sudo: the k230 Linux SDK build calls sudo. The container's runtime user
#         (created by entrypoint.sh) gets passwordless sudo via sudoers.d.
#   pcpp: pure-Python C preprocessor used by the k230 Linux SDK build. Pinned so
#         a cold rebuild of this layer is reproducible.
RUN apt-get update && apt-get install -y --no-install-recommends sudo \
    && rm -rf /var/lib/apt/lists/* \
    && echo 'ALL ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/k230-nopasswd \
    && chmod 0440 /etc/sudoers.d/k230-nopasswd \
    && visudo -cf /etc/sudoers.d/k230-nopasswd \
    && pip3 install --no-cache-dir pcpp==1.30

# Additions for the NuttX toolchain refresh, again in their OWN trailing layer.
#   libtinfo5 / libncurses5: XuanTie LLVM V2.4.0 (TC6) binaries link
#         libtinfo.so.5 (ncurses 5); without it clang does not even start.
RUN apt-get update && apt-get install -y --no-install-recommends libtinfo5 libncurses5 \
    && rm -rf /var/lib/apt/lists/*

# Additions for the dual-system SDK (kendryte/k230_sdk, Linux + RT-Smart), again
# in their OWN trailing layer.
#   libyaml-dev: mpp's host tool k230dwmapgen (src/big/mpp/userapps/src/sensor/
#         dewarp) does pkg_check_modules(yaml-0.1) at configure time.
#   fakeroot: the final `build-image` step (board/common/gen_image_script/
#         gen_image_comm_func.sh) runs the HOST fakeroot, not buildroot's.
RUN apt-get update && apt-get install -y --no-install-recommends libyaml-dev fakeroot \
    && rm -rf /var/lib/apt/lists/*

# GNU mtools 4.0.48 into /usr/local/bin (ahead of /usr/bin on PATH), shadowing
# Ubuntu 22.04's mtools, which is really 4.0.32 ("4.0.33-1+really4.0.32").
# 4.0.32's batch mode is broken: the genimage C binary built above populates
# vfat images with `mcopy -bsp`, and on the dual-system SDK's app.vfat (256 MiB,
# mkdosfs -s 32, ~92 MB of big-core ELFs) that dies with "Internal error, size
# too big / Streamcache allocation problem", failing `make build-image`. Same
# input works without -b, and works with -b on 4.0.48. The apt mtools stays
# installed (other packages depend on it); only PATH precedence changes.
RUN curl -fsSL https://ftp.gnu.org/gnu/mtools/mtools-4.0.48.tar.gz -o /tmp/mtools.tar.gz \
    && echo "88f273c6629ad5464482e98a9980727f585eead8736c50717c95e36f05ca05dc  /tmp/mtools.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/mtools.tar.gz -C /tmp \
    && cd /tmp/mtools-4.0.48 \
    && ./configure --prefix=/usr/local --disable-floppyd \
    && make -j"$(nproc)" && make install \
    && cd / && rm -rf /tmp/mtools.tar.gz /tmp/mtools-4.0.48 \
    && mcopy --version | head -1 | grep -q '4.0.48'

# Buildroot 2021.02 host-glibc patches for the dual-system SDK, injected at run
# time by entrypoint.sh (setup_dual_sdk_compat). See compat/README.md.
COPY compat/buildroot-2021.02 /opt/k230-compat/buildroot-2021.02

# Copy scripts
COPY scripts/entrypoint.sh /entrypoint.sh
COPY scripts/toolchain.sh /usr/local/bin/toolchain.sh
COPY scripts/download-toolchains /usr/local/bin/download-toolchains
COPY scripts/list-toolchains /usr/local/bin/list-toolchains
COPY scripts/nncase /usr/local/bin/nncase
RUN chmod +x /entrypoint.sh \
    /usr/local/bin/toolchain.sh \
    /usr/local/bin/download-toolchains \
    /usr/local/bin/list-toolchains \
    /usr/local/bin/nncase

ENTRYPOINT ["/entrypoint.sh"]
