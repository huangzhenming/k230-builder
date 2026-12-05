#!/bin/bash
set -e

# ============================================
# User mapping configuration
# ============================================
HOST_UID=${HOST_UID:-1000}
HOST_GID=${HOST_GID:-1000}
USERNAME=${USERNAME:-k230}

# ============================================
# Create user if not exists
# ============================================
create_user() {
    # Check if group already exists
    if getent group "$HOST_GID" > /dev/null 2>&1; then
        GROUP_NAME=$(getent group "$HOST_GID" | cut -d: -f1)
    else
        GROUP_NAME="$USERNAME"
        echo "[k230] Creating group: $GROUP_NAME (GID: $HOST_GID)"
        groupadd -g "$HOST_GID" "$GROUP_NAME"
    fi

    # Check if user already exists
    if id "$HOST_UID" > /dev/null 2>&1; then
        USERNAME=$(id -un "$HOST_UID")
        echo "[k230] User already exists: $USERNAME (UID: $HOST_UID)"
    else
        echo "[k230] Creating user: $USERNAME (UID: $HOST_UID, GID: $HOST_GID)"
        useradd -m -u "$HOST_UID" -g "$HOST_GID" -s /bin/bash "$USERNAME"
    fi
}

# ============================================
# Setup SSH keys and Git config from host
# ============================================
setup_host_config() {
    local home_dir
    home_dir=$(getent passwd "$HOST_UID" | cut -d: -f6)

    # SSH: copy keys from host mount to user home
    if [ -d /tmp/host-ssh ] && [ -n "$(ls -A /tmp/host-ssh 2>/dev/null)" ]; then
        mkdir -p "$home_dir/.ssh"
        cp -r /tmp/host-ssh/* "$home_dir/.ssh/"
        chmod 700 "$home_dir/.ssh"
        chmod 600 "$home_dir/.ssh"/* 2>/dev/null || true
        chown -R "$HOST_UID:$HOST_GID" "$home_dir/.ssh"
        echo "[k230] SSH keys loaded from host"
    fi

    # Git config: copy from host mount to user home
    if [ -f /tmp/host-gitconfig ]; then
        cp /tmp/host-gitconfig "$home_dir/.gitconfig"
        chown "$HOST_UID:$HOST_GID" "$home_dir/.gitconfig"
        echo "[k230] Git config loaded from host"
    fi
}

# ============================================
# Setup environment
# ============================================
k230_setup_env() {
    # Set HOME/USER/LOGNAME for correct gosu behavior
    HOME=$(getent passwd "$HOST_UID" | cut -d: -f6)
    export HOME
    export USER="$USERNAME"
    export LOGNAME="$USERNAME"

    # TC1: xuantie-5.10.4
    if [ -d "/opt/toolchains/Xuantie-900-gcc-linux-5.10.4-glibc-x86_64-V2.6.0/bin" ]; then
        export PATH="/opt/toolchains/Xuantie-900-gcc-linux-5.10.4-glibc-x86_64-V2.6.0/bin:$PATH"
    fi
    # TC2: xuantie-6.6.0
    if [ -d "/opt/toolchains/Xuantie-900-gcc-linux-6.6.0-glibc-x86_64-V3.0.2/bin" ]; then
        export PATH="/opt/toolchains/Xuantie-900-gcc-linux-6.6.0-glibc-x86_64-V3.0.2/bin:$PATH"
    fi
    # TC3: musl
    if [ -d "/opt/toolchains/riscv64-linux-musleabi_for_x86_64-pc-linux-gnu/bin" ]; then
        export PATH="/opt/toolchains/riscv64-linux-musleabi_for_x86_64-pc-linux-gnu/bin:$PATH"
    fi
    # TC4: ilp32 (bin dir is under riscv/ subdirectory)
    if [ -d "/opt/toolchains/riscv64ilp32-elf-ubuntu-22.04-gcc-nightly-2024.06.25/riscv/bin" ]; then
        export PATH="/opt/toolchains/riscv64ilp32-elf-ubuntu-22.04-gcc-nightly-2024.06.25/riscv/bin:$PATH"
    fi
    # TC5: NuttX default bare-metal GCC (riscv-none-elf- + riscv64-unknown-elf-
    # symlinks). Dir comes from toolchain.sh (single source of truth), so a
    # legacy 13.2 install (TC8) left in the volume is never put on PATH.
    # TC6 (XuanTie LLVM), TC7 (xPack 15), TC8 (xPack 13.2): download-only,
    # intentionally NOT on PATH -- use them explicitly by full path.
    local tc5_dir
    tc5_dir=$(bash -c 'source /usr/local/bin/toolchain.sh >/dev/null 2>&1; echo "$TC5_DIR"')
    if [ -n "$tc5_dir" ] && [ -d "/opt/toolchains/$tc5_dir/bin" ]; then
        export PATH="/opt/toolchains/$tc5_dir/bin:$PATH"
    fi

    # Ensure workspace directory exists and has correct ownership
    mkdir -p /workspace
    chown "$HOST_UID:$HOST_GID" /workspace
}

# ============================================
# Prepare nncase build caches (conan / NuGet)
# ============================================
# These live inside the persistent /opt/toolchains volume (CONAN_HOME /
# NUGET_PACKAGES are set as image ENV) so third-party deps download once. They
# are created as root here, then handed to the build user so it can write them.
prepare_build_caches() {
    local d
    for d in "${CONAN_HOME:-}" "${NUGET_PACKAGES:-}"; do
        [ -n "$d" ] || continue
        mkdir -p "$d"
        chown "$HOST_UID:$HOST_GID" "$d" 2>/dev/null || true
    done
}

# ============================================
# Dual-system SDK (kendryte/k230_sdk, Linux + RT-Smart) compatibility
# ============================================
# The dual-system SDK pins Buildroot 2021.02-git (commit 9d1d4818, identical in
# every release v1.0.1 .. v2.1). Two of its HOST packages do not compile against
# this image's glibc 2.35 (the SDK's own Dockerfile is Ubuntu 20.04 / glibc 2.31):
#   host-m4 1.4.18       SIGSTKSZ is no longer a constant since glibc 2.34
#   host-fakeroot 1.25.3 _STAT_VER / __xstat removed in glibc 2.33
# The fixes are upstream Buildroot's own backports from 2021.02.12 LTS, shipped in
# /opt/k230-compat/buildroot-2021.02 and added to BR2_GLOBAL_PATCH_DIR without
# touching the SDK tree.
#
# Injection: MAKEFLAGS carries a command-line variable definition, so it reaches
# every nested make (SDK -> buildroot-ext -> buildroot) and overrides the
# assignment in buildroot's .config. A command-line value REPLACES rather than
# appends, so the SDK's own value ("$(TOPDIR)/../package/patches", identical in
# all its buildroot defconfigs) is reproduced in front of ours. `$$` keeps
# $(TOPDIR) unexpanded until buildroot itself, where it means the buildroot dir.
#
# Scope is deliberately narrow: this Buildroot only looks up <dir>/<package>/
# (no per-version subdirs), so the patches must never reach another SDK's newer
# Buildroot. Hence: exact BR2_VERSION match, and every buildroot defconfig must
# carry exactly the expected BR2_GLOBAL_PATCH_DIR line. Opt out: K230_SDK_COMPAT=0.
K230_DUAL_SDK_BR2_VERSION=9d1d4818c39d97ad7a1cdf6e075b9acae6dfff71
K230_DUAL_SDK_COMPAT_DIR=/opt/k230-compat/buildroot-2021.02
setup_dual_sdk_compat() {
    local ws=/workspace brx=/workspace/src/little/buildroot-ext cfg
    local sdk_gpd='BR2_GLOBAL_PATCH_DIR="$(TOPDIR)/../package/patches"'
    [ "${K230_SDK_COMPAT:-1}" = 0 ] && return 0
    [ -f "$ws/repo.mak" ] && [ -f "$brx/Makefile" ] || return 0
    grep -Eq "^BR2_VERSION[[:space:]]*=[[:space:]]*$K230_DUAL_SDK_BR2_VERSION\$" "$brx/Makefile" || return 0
    [ -d "$K230_DUAL_SDK_COMPAT_DIR" ] || return 0
    for cfg in "$brx"/configs/*_defconfig; do
        [ -e "$cfg" ] || continue
        if [ "$(grep -c '^BR2_GLOBAL_PATCH_DIR=' "$cfg")" != 1 ] || ! grep -qxF "$sdk_gpd" "$cfg"; then
            echo "[k230] warning: dual-system SDK detected, but $(basename "$cfg") sets an unexpected"
            echo "[k230]   BR2_GLOBAL_PATCH_DIR; NOT injecting the glibc compat patches (m4/fakeroot)."
            return 0
        fi
    done
    export MAKEFLAGS="${MAKEFLAGS:+$MAKEFLAGS }BR2_GLOBAL_PATCH_DIR=\$\$(TOPDIR)/../package/patches\\ $K230_DUAL_SDK_COMPAT_DIR"
    echo "[k230] dual-system SDK detected: buildroot glibc compat patches enabled (K230_SDK_COMPAT=0 to disable)"
}

# ============================================
# Main execution
# ============================================
create_user

setup_host_config

# One-time NuttX toolchain migration for volumes populated by an older image
# (xPack 13.2 -> TC5 xPack 14.3). Must run BEFORE k230_setup_env so the new
# dir is on PATH. Fails loud: a NuttX volume is never left on 13.2 silently.
case "${1:-}" in
    list-toolchains) ;;
    *)
        if ! bash -c 'source /usr/local/bin/toolchain.sh && migrate_nuttx_toolchain'; then
            exit 1
        fi
        ;;
esac

# (Re)build PATH now that any freshly-downloaded toolchains exist on disk.
k230_setup_env

# Make the nncase conan/NuGet caches writable by the build user.
prepare_build_caches

# Dual-system SDK: inject Buildroot host-glibc patches via MAKEFLAGS (exported,
# so gosu/env below pass it on to the build command and interactive shells).
setup_dual_sdk_compat

case "${1:-}" in
    download-toolchains|list-toolchains)
        exec /usr/local/bin/"$1" "${@:2}"
        ;;
esac

# When the host docker socket is mounted (needed for `nncase wheel`, whose
# cibuildwheel spawns sibling manylinux containers), grant the build user access
# to it: add them to the socket's group and drop to the username form of gosu so
# supplementary groups apply. Without a socket, behavior is byte-identical to
# before (gosu uid:gid, no supplementary groups).
GOSU_SPEC="$HOST_UID:$HOST_GID"
if [ -S /var/run/docker.sock ]; then
    SOCK_GID=$(stat -c %g /var/run/docker.sock 2>/dev/null || true)
    if [ -n "$SOCK_GID" ]; then
        if getent group "$SOCK_GID" >/dev/null 2>&1; then
            SOCK_GRP=$(getent group "$SOCK_GID" | cut -d: -f1)
        else
            SOCK_GRP=dockersock
            groupadd -g "$SOCK_GID" "$SOCK_GRP" 2>/dev/null || true
        fi
        usermod -aG "$SOCK_GID" "$USERNAME" 2>/dev/null || true
        GOSU_SPEC="$HOST_UID"
    fi
fi

echo "[k230] Switching to user: $USERNAME"
if [ $# -eq 0 ]; then
    exec gosu "$GOSU_SPEC" env \
        HOME="$HOME" USER="$USER" LOGNAME="$LOGNAME" PATH="$PATH" \
        bash
else
    exec gosu "$GOSU_SPEC" env \
        HOME="$HOME" USER="$USER" LOGNAME="$LOGNAME" PATH="$PATH" \
        "$@"
fi
