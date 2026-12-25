#!/usr/bin/env bash
# Builds FFmpeg's shared libraries for one target (static for the iOS slices)
# and packs dist/ffmpeg-<target>.tar.gz:
#
#   ./build.sh linux-x64
#
# Targets: android-arm64, ios-device-arm64, ios-simulator-arm64, macos-arm64,
# linux-x64, win-x64.
set -euo pipefail

target=${1:?usage: build.sh <target>}
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/versions.sh"
work=${WORK:-$here/build}
dist=${DIST:-$here/dist}

api=26       # Entoli's Android minSdk
ios_min=26.0 # Entoli's iOS deployment target
mac_min=15.0 # Entoli's macOS deployment target

jobs=${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

mkdir -p "$work" "$dist"
src=$work/ffmpeg-$FFMPEG_VERSION
if [ ! -f "$src/configure" ]; then
  tarball=${src}.tar.xz
  curl -fsSL --retry 5 --retry-delay 2 -o "$tarball" "$FFMPEG_URL"
  echo "$FFMPEG_SHA256  $tarball" | sha256 -c -
  tar -xJf "$tarball" -C "$work"
fi

stage=$work/stage/$target
rm -rf "$stage"

# No GPL, no non-free, no version 3, no programs, no network: these libraries
# ship inside closed-source apps, and nothing GPL may link with them. The shim
# works on local files, so network protocols are not needed either.
common=(
  --prefix="$stage"
  --enable-shared
  --disable-static
  --disable-programs
  --disable-doc
  --disable-debug
  --disable-gpl
  --disable-nonfree
  --disable-version3
  --disable-autodetect
  # --disable-autodetect drops zlib, and PNG's encoder and decoder need it.
  # zlib is permissive and every target's toolchain carries it.
  --enable-zlib
  --disable-network
  --disable-avdevice
  --enable-pic
)

args=()
case $target in
  android-arm64)
    ndk=${ANDROID_NDK_LATEST_HOME:?ANDROID_NDK_LATEST_HOME must point at an NDK}
    tc=$ndk/toolchains/llvm/prebuilt/linux-x86_64
    cc=$tc/bin/aarch64-linux-android$api-clang
    args=(
      --enable-cross-compile
      --target-os=android
      --arch=aarch64
      --sysroot="$tc/sysroot"
      --cxx="$cc++"
      --ar="$tc/bin/llvm-ar"
      --nm="$tc/bin/llvm-nm"
      --ranlib="$tc/bin/llvm-ranlib"
      --strip="$tc/bin/llvm-strip"
      # Android 15 enforces 16 KB page sizes on some devices.
      --extra-ldflags="-Wl,-z,max-page-size=16384"
    )
    ;;
  ios-device-arm64|ios-simulator-arm64)
    sdk=iphoneos
    min=-miphoneos-version-min=$ios_min
    if [ "$target" = ios-simulator-arm64 ]; then
      sdk=iphonesimulator
      min=-mios-simulator-version-min=$ios_min
    fi
    cc=$(xcrun --sdk "$sdk" -f clang)
    flags="-arch arm64 $min"
    args=(
      --enable-cross-compile
      --target-os=darwin
      --arch=arm64
      --sysroot="$(xcrun --sdk "$sdk" --show-sdk-path)"
      --enable-videotoolbox
      --install-name-dir=@rpath
      --extra-cflags="$flags"
      --extra-ldflags="$flags"
      # iOS rejects a framework that nests dylibs in its Frameworks directory,
      # so the iOS slices are static archives linked into EntoliMedia.framework.
      --enable-static
      --disable-shared
    )
    ;;
  macos-arm64)
    cc=clang
    flags="-arch arm64 -mmacosx-version-min=$mac_min"
    args=(
      --enable-videotoolbox
      --install-name-dir=@rpath
      --extra-cflags="$flags"
      --extra-ldflags="$flags"
    )
    ;;
  linux-x64)
    cc=cc
    ;;
  win-x64)
    cc=gcc
    args=(
      --target-os=mingw32
      --arch=x86_64
    )
    ;;
  *)
    echo "unknown target: $target" >&2
    exit 2
    ;;
esac
args+=( --cc="$cc" )

cd "$src"
# A fresh tarball ships Makefile but no ffbuild/config.mak, so distclean fails
# before the first configure. Objects from another target cannot be reused.
if [ -f ffbuild/config.mak ]; then
  make distclean >/dev/null
fi
cmd=(./configure "${common[@]}" "${args[@]}")
"${cmd[@]}"

# Refuse a configuration whose licence forbids shipping inside a closed-source
# app as a shared library.
for flag in GPL NONFREE VERSION3; do
  if ! grep -qx "#define CONFIG_$flag 0" config.h; then
    echo "expected CONFIG_$flag 0 in config.h; refusing to build" >&2
    exit 1
  fi
done
# zlib is the one external library asked for, and configure only warns when
# its probe fails: without this, the archive quietly loses PNG.
if ! grep -qx "#define CONFIG_ZLIB 1" config.h; then
  echo "zlib was not found; refusing to build without PNG" >&2
  exit 1
fi

make -j"$jobs"
make install

# The .pc files carry the staging prefix and nothing here consumes them.
rm -rf "$stage/lib/pkgconfig"

# MSYS2's zlib is a DLL the FFmpeg DLLs import, and nothing else copies it.
if [ "$target" = win-x64 ]; then
  for dll in /mingw64/bin/libz-*.dll; do
    if [ -f "$dll" ]; then cp "$dll" "$stage/bin/"; fi
  done
fi

cp "$src/LICENSE.md" "$stage/LICENSE.md"
cp "$src/COPYING.LGPLv2.1" "$stage/COPYING.LGPLv2.1"
printf '%s\n' "${cmd[@]}" > "$stage/build-config.txt"

compiler=$("$cc" --version | sed -n 1p)
json_escape() {
  sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\r' | tr '\n\t' '  ' | sed 's/ *$//'
}
cat > "$stage/manifest.json" <<EOF
{
  "library": "ffmpeg",
  "version": "$FFMPEG_VERSION",
  "target": "$target",
  "source_url": "$FFMPEG_URL",
  "source_sha256": "$FFMPEG_SHA256",
  "config": "$(json_escape < "$stage/build-config.txt")",
  "compiler": "$(printf '%s\n' "$compiler" | json_escape)",
  "commit": "${GITHUB_SHA:-local}"
}
EOF

tar -czf "$dist/ffmpeg-$target.tar.gz" -C "$stage" .
echo "wrote $dist/ffmpeg-$target.tar.gz"
