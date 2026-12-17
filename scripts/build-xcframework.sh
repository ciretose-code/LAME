#!/usr/bin/env bash
# Build LAME 4.1 as a dynamic Apple xcframework (LGPL requires dynamic linking
# when shipping in an app). Source of truth for fetch + compile + package.
#
# Usage:
#   ./scripts/build-xcframework.sh
#   BUILD_IOS=0 ./scripts/build-xcframework.sh   # macOS only
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

LAME_VERSION="4.1"
TARBALL_NAME="lame-${LAME_VERSION}.tar.gz"
TARBALL_URL="https://downloads.sourceforge.net/project/lame/lame/${LAME_VERSION}/${TARBALL_NAME}"
TARBALL_SHA256="9e429838b6f7d222c1c8b13aba22adf51a3dbb5e85ef835a1a9dc3d17967bb11"

MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-11.0}"
IOS_DEPLOYMENT_TARGET="${IOS_DEPLOYMENT_TARGET:-12.0}"
# arm64 Simulator begins at iOS 14. A lower -mios-simulator-version-min is clamped.
IOS_SIM_DEPLOYMENT_TARGET="${IOS_SIM_DEPLOYMENT_TARGET:-14.0}"
BUILD_IOS="${BUILD_IOS:-1}"
JOBS="$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"

VENDOR_DIR="${ROOT}/vendor"
DOWNLOAD_DIR="${VENDOR_DIR}/downloads"
SRC_PARENT="${VENDOR_DIR}/src"
SRC_DIR="${SRC_PARENT}/lame-${LAME_VERSION}"
BUILD_DIR="${ROOT}/build"
FRAMEWORKS_DIR="${BUILD_DIR}/frameworks"
XCFRAMEWORK="${ROOT}/LAME.xcframework"

export ac_cv_prog_cc_c23=no
# LAME 4.1's export-list probe links with `-undefined dynamic_lookup`. Current
# Apple ld rejects that for a shared-cache-eligible dylib, so configure would
# skip include/libmp3lame.sym and export every symbol. The real link passes
# `-no-undefined`, which drops that flag and accepts `-exported_symbols_list`.
export lame_cv_export_list=yes
export MACOSX_DEPLOYMENT_TARGET

log() { printf '%s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

require_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

fetch_tarball() {
    mkdir -p "$DOWNLOAD_DIR"
    local dest="${DOWNLOAD_DIR}/${TARBALL_NAME}"
    if [[ -f "$dest" ]]; then
        local have
        have="$(shasum -a 256 "$dest" | awk '{print $1}')"
        if [[ "$have" == "$TARBALL_SHA256" ]]; then
            log "Using cached tarball: $dest"
            return
        fi
        log "Cached tarball checksum mismatch; re-downloading."
        rm -f "$dest"
    fi
    log "Downloading ${TARBALL_URL}"
    curl -L --fail --retry 3 -o "$dest" "$TARBALL_URL"
    local have
    have="$(shasum -a 256 "$dest" | awk '{print $1}')"
    [[ "$have" == "$TARBALL_SHA256" ]] || die "sha256 mismatch for ${TARBALL_NAME}: got ${have}, expected ${TARBALL_SHA256}"
}

extract_source() {
    mkdir -p "$SRC_PARENT"
    if [[ -f "${SRC_DIR}/configure" ]]; then
        log "Using extracted source: $SRC_DIR"
        return
    fi
    log "Extracting ${TARBALL_NAME}"
    rm -rf "$SRC_DIR"
    tar -xzf "${DOWNLOAD_DIR}/${TARBALL_NAME}" -C "$SRC_PARENT"
    [[ -f "${SRC_DIR}/configure" ]] || die "expected ${SRC_DIR}/configure after extract"
}

sdk_path() {
    xcrun --sdk "$1" --show-sdk-path
}

# $1 = label (macos-arm64, ios-arm64, ...)
# $2 = sdk name (macosx, iphoneos, iphonesimulator)
# $3 = arch
# $4 = host triple
# $5 = extra CFLAGS/LDFLAGS (min-version flags)
configure_and_build() {
    local label="$1"
    local sdk="$2"
    local arch="$3"
    local host="$4"
    local minflags="$5"

    local prefix="${BUILD_DIR}/prefix/${label}"
    local work="${BUILD_DIR}/obj/${label}"
    local sysroot
    sysroot="$(sdk_path "$sdk")"

    rm -rf "$work" "$prefix"
    mkdir -p "$work" "$prefix"
    # Fresh copy so parallel-ish sequential configures don't clobber one tree.
    rsync -a --delete "${SRC_DIR}/" "${work}/"

    local cflags="-arch ${arch} -isysroot ${sysroot} ${minflags} -O2 -fPIC -Wno-implicit-function-declaration"
    local ldflags="-arch ${arch} -isysroot ${sysroot} ${minflags}"

    log "=== configure ${label} (${sdk} ${arch}) ==="
    (
        set -euo pipefail
        cd "$work"
        # Avoid picking up Homebrew mpg123 when cross-compiling for iOS.
        export PKG_CONFIG_LIBDIR="${sysroot}/usr/lib/pkgconfig"
        export PKG_CONFIG_PATH=""
        export CC="clang"
        export CFLAGS="$cflags"
        export CPPFLAGS="-isysroot ${sysroot}"
        export LDFLAGS="$ldflags"
        ./configure \
            --prefix="$prefix" \
            --host="$host" \
            --build="$(./config.guess)" \
            --enable-shared \
            --disable-static \
            --disable-frontend \
            --disable-decoder \
            --disable-dependency-tracking \
            --disable-debug
        log "=== make ${label} ==="
        make -j"$JOBS"
        make install
    )

    local dylib="${prefix}/lib/libmp3lame.dylib"
    [[ -f "$dylib" ]] || die "missing shared library after ${label} install: $dylib"
    # Prefer the real dylib (libmp3lame.0.dylib) so install_name_tool
    # does not follow a symlink into a path that includes captured junk.
    if [[ -e "${prefix}/lib/libmp3lame.0.dylib" ]]; then
        dylib="${prefix}/lib/libmp3lame.0.dylib"
    fi
    printf '%s\n' "$dylib" >"${BUILD_DIR}/obj/${label}.dylib-path"
}

write_info_plist() {
    local dest="$1"
    local platform="$2" # macos / ios / iossim
    local supported minimum
    case "$platform" in
        macos) supported="MacOSX"; minimum="$MACOSX_DEPLOYMENT_TARGET" ;;
        ios) supported="iPhoneOS"; minimum="$IOS_DEPLOYMENT_TARGET" ;;
        iossim) supported="iPhoneSimulator"; minimum="$IOS_SIM_DEPLOYMENT_TARGET" ;;
        *) die "unknown plist platform: $platform" ;;
    esac
    cat >"$dest" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>en</string>
	<key>CFBundleExecutable</key>
	<string>LAME</string>
	<key>CFBundleIdentifier</key>
	<string>code.ciretose.LAME</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>LAME</string>
	<key>CFBundlePackageType</key>
	<string>FMWK</string>
	<key>CFBundleShortVersionString</key>
	<string>${LAME_VERSION}</string>
	<key>CFBundleVersion</key>
	<string>${LAME_VERSION}</string>
	<key>CFBundleSupportedPlatforms</key>
	<array>
		<string>${supported}</string>
	</array>
	<key>MinimumOSVersion</key>
	<string>${minimum}</string>
</dict>
</plist>
EOF
}

copy_headers() {
    local dest="$1"
    mkdir -p "$dest"
    cp "${SRC_DIR}/include/lame.h" "$dest/lame.h"
}

assemble_macos_framework() {
    local binary="$1"
    local dest="$2"
    local fw="${dest}/LAME.framework"
    rm -rf "$fw"
    mkdir -p "${fw}/Versions/A/Headers" "${fw}/Versions/A/Modules" "${fw}/Versions/A/Resources"
    cp "$binary" "${fw}/Versions/A/LAME"
    chmod +x "${fw}/Versions/A/LAME"
    copy_headers "${fw}/Versions/A/Headers"
    cp "${ROOT}/Support/module.modulemap" "${fw}/Versions/A/Modules/module.modulemap"
    write_info_plist "${fw}/Versions/A/Resources/Info.plist" macos
    install_name_tool -id "@rpath/LAME.framework/Versions/A/LAME" "${fw}/Versions/A/LAME"
    ln -s A "${fw}/Versions/Current"
    ln -s Versions/Current/LAME "${fw}/LAME"
    ln -s Versions/Current/Headers "${fw}/Headers"
    ln -s Versions/Current/Modules "${fw}/Modules"
    ln -s Versions/Current/Resources "${fw}/Resources"
}

assemble_ios_framework() {
    local binary="$1"
    local dest="$2"
    local platform="$3"
    local fw="${dest}/LAME.framework"
    rm -rf "$fw"
    mkdir -p "${fw}/Headers" "${fw}/Modules"
    cp "$binary" "${fw}/LAME"
    chmod +x "${fw}/LAME"
    copy_headers "${fw}/Headers"
    cp "${ROOT}/Support/module.modulemap" "${fw}/Modules/module.modulemap"
    write_info_plist "${fw}/Info.plist" "$platform"
    install_name_tool -id "@rpath/LAME.framework/LAME" "${fw}/LAME"
}

smoke_nm() {
    local binary="$1"
    if ! nm -gU "$binary" | grep -q '_lame_init$'; then
        die "smoke test failed: _lame_init not found in $binary"
    fi
    log "smoke: _lame_init present in $(basename "$(dirname "$binary")")/$(basename "$binary")"
}

require_cmd curl
require_cmd shasum
require_cmd tar
require_cmd make
require_cmd clang
require_cmd xcrun
require_cmd xcodebuild
require_cmd lipo
require_cmd install_name_tool
require_cmd rsync
require_cmd nm

log "Xcode: $(xcodebuild -version | tr '\n' ' ')"
log "Tarball: ${TARBALL_URL}"
log "SHA256:  ${TARBALL_SHA256}"

fetch_tarball
extract_source

rm -rf "$BUILD_DIR" "$XCFRAMEWORK"
mkdir -p "$FRAMEWORKS_DIR"

MAC_MIN="-mmacosx-version-min=${MACOSX_DEPLOYMENT_TARGET}"
IOS_MIN="-miphoneos-version-min=${IOS_DEPLOYMENT_TARGET}"
SIM_MIN="-mios-simulator-version-min=${IOS_SIM_DEPLOYMENT_TARGET}"

log "Building macOS arm64 (Apple Silicon only)"
configure_and_build macos-arm64 macosx arm64 aarch64-apple-darwin "$MAC_MIN"
MAC_ARM64="$(cat "${BUILD_DIR}/obj/macos-arm64.dylib-path")"
log "macos arm64: $(lipo -info "$MAC_ARM64")"

assemble_macos_framework "$MAC_ARM64" "${FRAMEWORKS_DIR}/macos"
smoke_nm "${FRAMEWORKS_DIR}/macos/LAME.framework/Versions/A/LAME"

XC_ARGS=(-create-xcframework)
XC_ARGS+=(-framework "${FRAMEWORKS_DIR}/macos/LAME.framework")

if [[ "$BUILD_IOS" == "1" ]]; then
    if (configure_and_build ios-arm64 iphoneos arm64 aarch64-apple-darwin "$IOS_MIN"); then
        IOS_ARM64="$(cat "${BUILD_DIR}/obj/ios-arm64.dylib-path")"
        assemble_ios_framework "$IOS_ARM64" "${FRAMEWORKS_DIR}/ios" ios
        smoke_nm "${FRAMEWORKS_DIR}/ios/LAME.framework/LAME"
        XC_ARGS+=(-framework "${FRAMEWORKS_DIR}/ios/LAME.framework")
        log "iOS device slice ready."
    else
        log "warning: iOS device build failed (macOS slice is still usable)."
    fi

    if (configure_and_build ios-sim-arm64 iphonesimulator arm64 aarch64-apple-darwin "$SIM_MIN"); then
        IOS_SIM="$(cat "${BUILD_DIR}/obj/ios-sim-arm64.dylib-path")"
        assemble_ios_framework "$IOS_SIM" "${FRAMEWORKS_DIR}/iossim" iossim
        smoke_nm "${FRAMEWORKS_DIR}/iossim/LAME.framework/LAME"
        XC_ARGS+=(-framework "${FRAMEWORKS_DIR}/iossim/LAME.framework")
        log "iOS simulator slice ready."
    else
        log "warning: iOS simulator build failed (macOS slice is still usable)."
    fi
else
    log "BUILD_IOS=0: skipping iOS slices."
fi

XC_ARGS+=(-output "$XCFRAMEWORK")
log "=== xcodebuild ${XC_ARGS[*]} ==="
xcodebuild "${XC_ARGS[@]}"

[[ -d "$XCFRAMEWORK" ]] || die "LAME.xcframework was not created"
[[ -f "${XCFRAMEWORK}/Info.plist" ]] || die "LAME.xcframework/Info.plist missing"

log ""
log "Created ${XCFRAMEWORK}"
log "Slices:"
plutil -p "${XCFRAMEWORK}/Info.plist" | sed -n '/AvailableLibraries/,/}/p' || true
find "$XCFRAMEWORK" -name LAME -type f -o -name LAME -type l | while read -r bin; do
    [[ -f "$bin" ]] || continue
    log "  $(lipo -info "$bin" 2>/dev/null || file "$bin")"
done
log "Size: $(du -sh "$XCFRAMEWORK" | awk '{print $1}')"
log "Done. Zip with: ditto -c -k --keepParent LAME.xcframework LAME.xcframework.zip"
