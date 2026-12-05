#!/bin/bash
set -e
set -u

TOOLCHAIN_ROOT=${K230_TOOLCHAIN_ROOT:-/opt/toolchains}

# ===== TC1: Xuantie-900 gcc 5.10.4 (glibc, bz2) =====
TC1_URLS=${TC1_URLS:-"https://download.kendryte.com/k230/toolchain/Xuantie-900-gcc-linux-5.10.4-glibc-x86_64-V2.6.0.tar.bz2"}
TC1_VERSION=${TC1_VERSION:-"V2.6.0"}
TC1_DIR=${TC1_DIR:-"Xuantie-900-gcc-linux-5.10.4-glibc-x86_64-V2.6.0"}
TC1_BIN=${TC1_BIN:-"riscv64-unknown-linux-gnu-gcc"}
TC1_BIN_FULL="bin/${TC1_BIN}"
TC1_SHA256=${TC1_SHA256:-"17decb02130b8d79a1eb8c2126e17749fbea603dae7d95f20cd4ab411f3f1a41"}

# ===== TC2: Xuantie-900 gcc 6.6.0 (glibc, gz) =====
TC2_URLS=${TC2_URLS:-"https://download.kendryte.com/k230/downloads/dl/gcc/Xuantie-900-gcc-linux-6.6.0-glibc-x86_64-V3.0.2-20250410.tar.gz"}
TC2_VERSION=${TC2_VERSION:-"V3.0.2"}
TC2_DIR=${TC2_DIR:-"Xuantie-900-gcc-linux-6.6.0-glibc-x86_64-V3.0.2"}
TC2_BIN=${TC2_BIN:-"riscv64-unknown-linux-gnu-gcc"}
TC2_BIN_FULL="bin/${TC2_BIN}"
TC2_SHA256=${TC2_SHA256:-"2215e1ffe1b9b9277b1f5af2f61102e83973163404f29b04da7097fdafa9e1b7"}

# ===== TC3: musl (RT-Smart, bz2) =====
TC3_URLS=${TC3_URLS:-"https://download.kendryte.com/k230/toolchain/riscv64-unknown-linux-musl-rv64imafdcv-lp64d-20230420.tar.bz2"}
TC3_VERSION=${TC3_VERSION:-"20230420"}
TC3_DIR=${TC3_DIR:-"riscv64-linux-musleabi_for_x86_64-pc-linux-gnu"}
TC3_BIN=${TC3_BIN:-"riscv64-unknown-linux-musl-gcc"}
TC3_BIN_FULL="bin/${TC3_BIN}"
TC3_SHA256=${TC3_SHA256:-"8e09965b2f5d9b6f19d7f552e63d09eb1d217451ba352e5196158e32fb0ee08a"}

# ===== TC4: ILP32 elf (riscv/ subdirectory, gz) =====
TC4_URLS=${TC4_URLS:-"https://github.com/ruyisdk/riscv-gnu-toolchain-rv64ilp32/releases/download/2024.06.25/riscv64ilp32-elf-ubuntu-22.04-gcc-nightly-2024.06.25-nightly.tar.gz"}
TC4_VERSION=${TC4_VERSION:-"2024.06.25"}
TC4_DIR=${TC4_DIR:-"riscv64ilp32-elf-ubuntu-22.04-gcc-nightly-2024.06.25"}
TC4_BIN=${TC4_BIN:-"riscv64-unknown-elf-gcc"}
TC4_BIN_FULL="riscv/bin/${TC4_BIN}"
TC4_SHA256=${TC4_SHA256:-"65cbdaa654890b02bf5d83c8f9a054bbf105126a08bb483d31620890851310bf"}

# Kendryte mirror for the NuttX-side toolchains (TC5..TC8). Always tried LAST
# (see _order_kendryte_last) -- GitHub first where a GitHub origin exists.
K230_TC_MIRROR=${K230_TC_MIRROR:-"https://download.kendryte.com/developer/tools/toolchains"}
XPACK_GH=https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack/releases/download

# ===== TC5: xPack riscv-none-elf GCC 14.3 -- DEFAULT NuttX toolchain =====
# NuttX's arch/risc-v cmake auto-detects `riscv-none-elf-gcc`.  We also symlink
# `riscv64-unknown-elf-*` (see _xpack_symlinks) so the OpenSBI make
# (CROSS_COMPILE=riscv64-unknown-elf-) and the host baseline both work.
# Was 13.2.0-2 up to image v0.4.x; that build now lives on as TC8, and an
# existing 13.2 install is migrated automatically (see migrate_nuttx_toolchain).
TC5_URLS=${TC5_URLS:-"$XPACK_GH/v14.3.0-1/xpack-riscv-none-elf-gcc-14.3.0-1-linux-x64.tar.gz $K230_TC_MIRROR/xpack-riscv-none-elf-gcc-14.3.0-1-linux-x64.tar.gz"}
TC5_VERSION=${TC5_VERSION:-"14.3.0-1"}
TC5_DIR=${TC5_DIR:-"xpack-riscv-none-elf-gcc-14.3.0-1"}
TC5_BIN=${TC5_BIN:-"riscv-none-elf-gcc"}
TC5_BIN_FULL="bin/${TC5_BIN}"
TC5_SHA256=${TC5_SHA256:-"be1768ef22789f4d9c41384e0261996f51724b84c2efa940d975dd7d9938c726"}  # xpack v14.3.0-1 linux-x64 (verified vs official .sha)

# ===== TC6: XuanTie LLVM V2.4.0 (clang 18.1.8, elf-newlib) -- download only =====
# Not wired into any build yet. Note for future use with NuttX: its bundled
# libgcc.a is posix-threaded against newlib pthread types and hangs C++ `throw`
# on NuttX -- link TC5's single-threaded libgcc.a instead (see the NuttX SDK's
# toolchain-selection doc). Binaries need libtinfo.so.5 (in the image).
TC6_URLS=${TC6_URLS:-"$K230_TC_MIRROR/Xuantie-900-llvm-elf-newlib-x86_64-V2.4.0-20260330.tar.gz"}
TC6_VERSION=${TC6_VERSION:-"V2.4.0-20260330"}
TC6_DIR=${TC6_DIR:-"Xuantie-900-llvm-elf-newlib-x86_64-V2.4.0"}
TC6_BIN=${TC6_BIN:-"clang"}
TC6_BIN_FULL="bin/${TC6_BIN}"
TC6_SHA256=${TC6_SHA256:-"991f5fc7e6880612879943f389aea441383bf2025fa8054f6ede6a31efe76a80"}
TC6_EXT=${TC6_EXT:-"gz"}

# ===== TC7: xPack riscv-none-elf GCC 15.2 -- download only =====
# Not the default: NuttX's bundled libc++ 17.0.6 headers do not compile with
# GCC 15 yet (see the NuttX SDK's toolchain-selection doc).
TC7_URLS=${TC7_URLS:-"$XPACK_GH/v15.2.0-1/xpack-riscv-none-elf-gcc-15.2.0-1-linux-x64.tar.gz $K230_TC_MIRROR/xpack-riscv-none-elf-gcc-15.2.0-1-linux-x64.tar.gz"}
TC7_VERSION=${TC7_VERSION:-"15.2.0-1"}
TC7_DIR=${TC7_DIR:-"xpack-riscv-none-elf-gcc-15.2.0-1"}
TC7_BIN=${TC7_BIN:-"riscv-none-elf-gcc"}
TC7_BIN_FULL="bin/${TC7_BIN}"
TC7_SHA256=${TC7_SHA256:-"aaaa8060c914851a3e5ee1ba82cc3d6f80972f90638a05c6e823a37557a33758"}

# ===== TC8: xPack riscv-none-elf GCC 13.2 -- legacy (former TC5), download only =====
# Same dir/version as the old TC5, so an existing install stays valid and is
# simply no longer put on PATH. Kept for fallback/bisecting only.
TC8_URLS=${TC8_URLS:-"$XPACK_GH/v13.2.0-2/xpack-riscv-none-elf-gcc-13.2.0-2-linux-x64.tar.gz"}
TC8_VERSION=${TC8_VERSION:-"13.2.0-2"}
TC8_DIR=${TC8_DIR:-"xpack-riscv-none-elf-gcc-13.2.0-2"}
TC8_BIN=${TC8_BIN:-"riscv-none-elf-gcc"}
TC8_BIN_FULL="bin/${TC8_BIN}"
TC8_SHA256=${TC8_SHA256:-"52545afb900200fbf65fe05f7ce7090b8a42c64091f4f5d43cae6bb68ea2434a"}

# ===== Check if toolchain is already installed and valid =====
# Args: DIR, VERSION, BIN (filename only), BIN_FULL (relative path from DIR)
check_toolchain() {
    local DIR=$1
    local VERSION=$2
    local BIN=$3
    local BIN_FULL=$4

    # 1. Check installation flag
    if [ ! -f "$DIR/.installed" ]; then
        echo "[k230] $DIR/.installed not found"
        return 1
    fi

    # 2. Check version file
    if [ ! -f "$DIR/.version" ]; then
        echo "[k230] $DIR/.version not found"
        return 1
    fi

    # 3. Check version match
    local INSTALLED_VERSION
    INSTALLED_VERSION=$(cat "$DIR/.version")
    if [ "$INSTALLED_VERSION" != "$VERSION" ]; then
        echo "[k230] version mismatch: installed=$INSTALLED_VERSION, expected=$VERSION"
        return 1
    fi

    # 4. Check critical binary exists
    if [ ! -f "$DIR/$BIN_FULL" ]; then
        echo "[k230] binary not found: $DIR/$BIN_FULL"
        return 1
    fi

    return 0
}

# ===== Order URLs so bandwidth-sensitive origins are tried LAST =====
# Toolchains can be ~2GB, so prefer any community/GitHub mirror and let the
# kendryte.com / canaan-creative.com origin serve traffic only as a last-resort
# fallback. Users can therefore keep a kendryte URL in TCx_URLS (now or later)
# without it being the default source.
_order_kendryte_last() {
    local u prim=() last=()
    for u in $1; do
        case "$u" in
            *kendryte.com*|*canaan-creative.com*) last+=("$u") ;;
            *)                                    prim+=("$u") ;;
        esac
    done
    printf '%s\n' "${prim[@]}" "${last[@]}"
}

# ===== Download with fallback (multiple space-separated URLs) =====
# Each source is validated after download (non-empty + optional sha256) so a
# partial/HTML-error/corrupt response falls through to the next source instead
# of poisoning extraction.
download_with_fallback() {
    local URLS=$1
    local OUTPUT=$2
    local SHA=${3:-}
    local url

    while IFS= read -r url; do
        [ -z "$url" ] && continue
        rm -f "$OUTPUT"          # fresh start per source (no cross-URL resume)
        echo "[k230] downloading: $url"
        if ! curl -L --fail \
                --connect-timeout 30 \
                --retry 20 \
                --retry-delay 5 \
                --show-error \
                -o "$OUTPUT" \
                "$url"; then
            echo "[k230] download failed, trying next source..."
            continue
        fi
        if [ ! -s "$OUTPUT" ]; then
            echo "[k230] downloaded file is empty, trying next source..."
            continue
        fi
        if [ -n "$SHA" ] && ! verify_sha256 "$OUTPUT" "$SHA"; then
            echo "[k230] checksum failed for this source, trying next..."
            continue
        fi
        echo "[k230] download success"
        return 0
    done < <(_order_kendryte_last "$URLS")

    rm -f "$OUTPUT"
    echo "[k230] error: all download sources failed"
    return 1
}

# ===== Verify SHA256 (optional, skipped if not configured) =====
verify_sha256() {
    local FILE=$1
    local EXPECTED=$2

    [ -z "$EXPECTED" ] && return 0

    local ACTUAL
    ACTUAL=$(sha256sum "$FILE" 2>/dev/null | awk '{print $1}')

    if [ -z "$ACTUAL" ] || [ "$ACTUAL" != "$EXPECTED" ]; then
        echo "[k230] error: sha256 mismatch"
        echo "[k230] expected: $EXPECTED"
        echo "[k230] actual:   $ACTUAL"
        return 1
    fi

    echo "[k230] sha256 verified"
    return 0
}

# ===== Install toolchain (generic, handles all 4 TCs) =====
# Args: NAME, VERSION, BIN (filename), BIN_FULL (relative path), URLS, SHA256, DIR_NAME, EXTENSION
install_toolchain() {
    local NAME=$1
    local VERSION=$2
    local BIN=$3
    local BIN_FULL=$4
    local URLS=$5
    local SHA256=$6
    local DIR_NAME=$7
    local EXTENSION=${8:-"bz2"}

    local DIR=$TOOLCHAIN_ROOT/$DIR_NAME
    local TMP=/tmp/${NAME}.tar.${EXTENSION}
    local LOCKFILE="$TOOLCHAIN_ROOT/.lock"

    # Acquire lock to prevent concurrent install of same toolchain
    exec 9>"$LOCKFILE"
    if ! flock -n 9; then
        echo "[k230] $NAME is being installed by another process, waiting..."
        flock 9
    fi

    # Check if already installed and valid
    if check_toolchain "$DIR" "$VERSION" "$BIN" "$BIN_FULL"; then
        echo "[k230] $NAME already installed (version=$VERSION)"
        exec 9>&-
        return 0
    fi

    echo "[k230] installing $NAME (version=$VERSION)..."

    # Clean up old installation
    rm -rf "$DIR"
    mkdir -p "$TOOLCHAIN_ROOT"

    # Download (validated per-source: non-empty + sha256 when configured)
    # Explicit checks, not `set -e`: callers run this under `if !`/`||`, where
    # errexit is suppressed and a failed download would fall through into the
    # extract/mv steps below (and could mv the whole toolchain root).
    if ! download_with_fallback "$URLS" "$TMP" "$SHA256"; then
        exec 9>&-
        return 1
    fi

    # Determine extraction command
    local EXTRACT_CMD=""
    case $EXTENSION in
        bz2) EXTRACT_CMD="tar -xjf" ;;
        gz)  EXTRACT_CMD="tar -xzf" ;;
        xz)  EXTRACT_CMD="tar -xJf" ;;
        *)   EXTRACT_CMD="tar -xf" ;;
    esac

    # Determine list flags
    local LIST_FLAGS=""
    case $EXTENSION in
        bz2) LIST_FLAGS="-tjf" ;;
        gz)  LIST_FLAGS="-tzf" ;;
        xz)  LIST_FLAGS="-tJf" ;;
        *)   LIST_FLAGS="-tf" ;;
    esac

    # Detect actual directory name inside tarball
    local EXTRACTED_DIR
    EXTRACTED_DIR=$(tar $LIST_FLAGS "$TMP" 2>/dev/null | head -1 | sed 's|^\./||' | cut -f1 -d"/")
    if [ -z "$EXTRACTED_DIR" ]; then
        echo "[k230] error: cannot read top-level dir from $TMP"
        rm -f "$TMP"; exec 9>&-
        return 1
    fi
    echo "[k230] extracted dir: $EXTRACTED_DIR"

    # Extract
    $EXTRACT_CMD "$TMP" -C "$TOOLCHAIN_ROOT"

    # Rename to SDK-expected directory name
    if [ -d "$TOOLCHAIN_ROOT/$EXTRACTED_DIR" ]; then
        if [ "$EXTRACTED_DIR" != "$DIR_NAME" ]; then
            mv "$TOOLCHAIN_ROOT/$EXTRACTED_DIR" "$DIR"
            echo "[k230] renamed $EXTRACTED_DIR -> $DIR_NAME"
        else
            echo "[k230] directory already named $DIR_NAME"
        fi
    else
        echo "[k230] error: unexpected directory structure in tarball"
        exit 1
    fi

    # Verify SHA256 (optional)
    if ! verify_sha256 "$TMP" "$SHA256"; then
        echo "[k230] error: integrity check failed"
        exit 1
    fi

    # Write version info
    echo "$VERSION" > "$DIR/.version"
    touch "$DIR/.installed"

    rm -f "$TMP"

    echo "[k230] $NAME installed (version=$VERSION)"
    exec 9>&-
}

# ===== Download functions for each toolchain =====

download_tc1() {
    install_toolchain \
        "tc1-xuantie-5.10.4" \
        "$TC1_VERSION" \
        "$TC1_BIN" \
        "$TC1_BIN_FULL" \
        "$TC1_URLS" \
        "$TC1_SHA256" \
        "$TC1_DIR" \
        "bz2"
}

download_tc2() {
    install_toolchain \
        "tc2-xuantie-6.6.0" \
        "$TC2_VERSION" \
        "$TC2_BIN" \
        "$TC2_BIN_FULL" \
        "$TC2_URLS" \
        "$TC2_SHA256" \
        "$TC2_DIR" \
        "gz"
}

download_tc3() {
    install_toolchain \
        "tc3-musl" \
        "$TC3_VERSION" \
        "$TC3_BIN" \
        "$TC3_BIN_FULL" \
        "$TC3_URLS" \
        "$TC3_SHA256" \
        "$TC3_DIR" \
        "bz2"
}

download_tc4() {
    install_toolchain \
        "tc4-ilp32" \
        "$TC4_VERSION" \
        "$TC4_BIN" \
        "$TC4_BIN_FULL" \
        "$TC4_URLS" \
        "$TC4_SHA256" \
        "$TC4_DIR" \
        "gz"
}

# riscv64-unknown-elf-* -> riscv-none-elf-* so the OpenSBI make
# (CROSS_COMPILE=riscv64-unknown-elf-) and the host baseline both resolve.
_xpack_symlinks() {
    local bindir="$TOOLCHAIN_ROOT/$1/bin" f base alias
    [ -d "$bindir" ] || return 0
    for f in "$bindir"/riscv-none-elf-*; do
        [ -e "$f" ] || continue
        base=$(basename "$f")
        alias="riscv64-unknown-elf-${base#riscv-none-elf-}"
        [ -e "$bindir/$alias" ] || ln -sf "$base" "$bindir/$alias"
    done
    echo "[k230] $1: riscv64-unknown-elf-* symlinks ready"
}

download_tc5() {
    install_toolchain "tc5-nuttx-gcc14" "$TC5_VERSION" "$TC5_BIN" "$TC5_BIN_FULL" \
        "$TC5_URLS" "$TC5_SHA256" "$TC5_DIR" "gz" || return 1
    _xpack_symlinks "$TC5_DIR"
}

download_tc6() {
    install_toolchain "tc6-xuantie-llvm" "$TC6_VERSION" "$TC6_BIN" "$TC6_BIN_FULL" \
        "$TC6_URLS" "$TC6_SHA256" "$TC6_DIR" "$TC6_EXT"
}

download_tc7() {
    install_toolchain "tc7-nuttx-gcc15" "$TC7_VERSION" "$TC7_BIN" "$TC7_BIN_FULL" \
        "$TC7_URLS" "$TC7_SHA256" "$TC7_DIR" "gz" || return 1
    _xpack_symlinks "$TC7_DIR"
}

download_tc8() {
    install_toolchain "tc8-nuttx-gcc13" "$TC8_VERSION" "$TC8_BIN" "$TC8_BIN_FULL" \
        "$TC8_URLS" "$TC8_SHA256" "$TC8_DIR" "gz" || return 1
    _xpack_symlinks "$TC8_DIR"
}

# ===== One-time migration of existing NuttX users: TC5 13.2 -> 14.3 =====
# An old image installed the NuttX toolchain as xpack 13.2 into the persistent
# volume. A volume holding that install but not the new TC5 belongs to a NuttX
# user, so fetch the new default once (fail loud -- never fall back to 13.2).
# The 13.2 dir is KEPT (now TC8, off PATH). Opt-out: K230_SKIP_TC_MIGRATE=1.
# Returns 0 when nothing to do or migrated, 1 when the download failed.
migrate_nuttx_toolchain() {
    [ "${K230_SKIP_TC_MIGRATE:-0}" = 1 ] && return 0
    [ -f "$TOOLCHAIN_ROOT/$TC8_DIR/.installed" ] || return 0
    check_toolchain "$TOOLCHAIN_ROOT/$TC5_DIR" "$TC5_VERSION" "$TC5_BIN" "$TC5_BIN_FULL" >/dev/null 2>&1 && return 0
    echo "[k230] ============================================================"
    echo "[k230] NuttX toolchain upgrade: xPack GCC 13.2 -> 14.3 (one-time, ~400 MB)"
    echo "[k230] The old 13.2 install is kept as TC8 but no longer on PATH."
    echo "[k230] ============================================================"
    if ! ( download_tc5 ) || ! check_toolchain "$TOOLCHAIN_ROOT/$TC5_DIR" "$TC5_VERSION" "$TC5_BIN" "$TC5_BIN_FULL" >/dev/null 2>&1; then
        echo "[k230] error: could not download the new NuttX toolchain (TC5 xPack 14.3)." >&2
        echo "[k230]   retry:     k230 download-toolchains nuttx" >&2
        echo "[k230]   offline:   K230_SKIP_TC_MIGRATE=1 k230 ...   (NuttX builds will then lack a toolchain on PATH)" >&2
        return 1
    fi
    echo "[k230] NuttX toolchain upgraded. Your NuttX SDK must be recent enough for GCC 14:"
    echo "[k230]   run 'k230 west update'. Free 1.9 GB later with:"
    echo "[k230]   docker run --rm -v k230_toolchains:/t alpine rm -rf /t/$TC8_DIR"
    return 0
}

# ===== Toolchain aliases: name -> space-separated TC list =====
# Single source of truth translating a CLI arg (bare TCn or a human name) into
# the TCs it needs. Pure/side-effect-free so it's unit-testable without docker.
# `rt-smart` is just an alias for `rtos` (same TC1+TC3 set); the rest of the
# project (nncase runtime target, K230_*_SDK_DIR) still says "rtos".
resolve_toolchain_set() {
    local norm
    norm=$(echo "${1:-}" | tr '[:upper:]' '[:lower:]')
    case "$norm" in
        tc1|tc2|tc3|tc4|tc5|tc6|tc7|tc8) echo "$norm" ;;
        linux)         echo "tc1 tc2" ;;
        rtos|rt-smart) echo "tc1 tc3" ;;
        # dual-system k230_sdk: Kconfig.toolchain hardcodes TC1 (Linux) + TC3 (RT-Smart)
        dual)          echo "tc1 tc3" ;;
        nuttx)         echo "tc5" ;;
        llvm)          echo "tc6" ;;
        all)           echo "tc1 tc2 tc3 tc5" ;;
        *) return 1 ;;
    esac
}

# ===== Setup environment variables =====
# Args: NAME (tc1, tc2, tc3, tc4, linux, rtos, all)
setup_env() {
    local NAME=${1:-all}

    case $NAME in
        tc1)
            export K230_LINUX_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC1_DIR
            export PATH=$K230_LINUX_TOOLCHAIN/bin:$PATH
            ;;
        tc2)
            export K230_LINUX_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC2_DIR
            export PATH=$K230_LINUX_TOOLCHAIN/bin:$PATH
            ;;
        tc3)
            export K230_RTOS_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC3_DIR
            export PATH=$K230_RTOS_TOOLCHAIN/bin:$PATH
            ;;
        tc4)
            export K230_ILP32_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC4_DIR
            export PATH=$K230_ILP32_TOOLCHAIN/riscv/bin:$PATH
            ;;
        tc5|nuttx)
            # NuttX bare-metal GCC (riscv-none-elf-, plus riscv64-unknown-elf- symlinks)
            export K230_NUTTX_TOOLCHAIN_DIR=$TOOLCHAIN_ROOT/$TC5_DIR
            export PATH=$K230_NUTTX_TOOLCHAIN_DIR/bin:$PATH
            ;;
        tc6|llvm)
            export K230_LLVM_TOOLCHAIN_DIR=$TOOLCHAIN_ROOT/$TC6_DIR
            export PATH=$K230_LLVM_TOOLCHAIN_DIR/bin:$PATH
            ;;
        tc7)
            export K230_NUTTX_TOOLCHAIN_DIR=$TOOLCHAIN_ROOT/$TC7_DIR
            export PATH=$K230_NUTTX_TOOLCHAIN_DIR/bin:$PATH
            ;;
        tc8)
            export K230_NUTTX_TOOLCHAIN_DIR=$TOOLCHAIN_ROOT/$TC8_DIR
            export PATH=$K230_NUTTX_TOOLCHAIN_DIR/bin:$PATH
            ;;
        linux)
            # linux SDK uses TC2 (6.6.0) as primary
            export K230_LINUX_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC2_DIR
            export PATH=$K230_LINUX_TOOLCHAIN/bin:$PATH
            ;;
        rtos)
            # rtos SDK uses TC3 (musl) as primary
            export K230_RTOS_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC3_DIR
            export PATH=$K230_RTOS_TOOLCHAIN/bin:$PATH
            ;;
        all)
            export K230_LINUX_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC2_DIR
            export K230_RTOS_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC3_DIR
            export K230_ILP32_TOOLCHAIN=$TOOLCHAIN_ROOT/$TC4_DIR
            export K230_NUTTX_TOOLCHAIN_DIR=$TOOLCHAIN_ROOT/$TC5_DIR
            export PATH=$K230_LINUX_TOOLCHAIN/bin:$K230_RTOS_TOOLCHAIN/bin:$K230_ILP32_TOOLCHAIN/riscv/bin:$K230_NUTTX_TOOLCHAIN_DIR/bin:$PATH
            ;;
        *)
            echo "[k230] error: unknown toolchain '$NAME'"
            echo "[k230] usage: setup_env {tc1..tc8|linux|rtos|nuttx|llvm|all}"
            return 1
            ;;
    esac
}
