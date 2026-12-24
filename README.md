# ffmpeg

FFmpeg release builds for Entoli.

`build.sh <target>` builds the tarball pinned in `versions.sh` into shared
libraries (`libavcodec`, `libavformat`, `libavutil`, `libavfilter`, `libswscale`,
`libswresample`), and `.github/workflows/build.yml` publishes one release per
version: tag `ffmpeg-<version>`, one archive per target, the pinned source
tarball with its upstream signature, and `SHA256SUMS`.

Targets: `android-arm64`, `ios-device-arm64`, `ios-simulator-arm64`,
`macos-arm64`, `linux-x64`, `win-x64`.

Each archive holds `include/` and `lib/` (on Windows the DLLs are in `bin/`),
`LICENSE.md`, `COPYING.LGPLv2.1`, `build-config.txt` with the configure line, and
`manifest.json`.

FFmpeg is LGPL-2.1-or-later. It is configured without GPL or non-free components
(`--disable-gpl --disable-nonfree --disable-version3`), without programs and
without network protocols, and shipped as shared libraries; the release carries
the source tarball, which is the source offer. VideoToolbox is enabled on Apple.

Build locally with `./build.sh <target>` on a host that matches: Linux with
`ANDROID_NDK_LATEST_HOME` set for `android-arm64`, Linux with `nasm` for
`linux-x64`, macOS with Xcode for the Apple targets, MSYS2 MINGW64 for `win-x64`.
