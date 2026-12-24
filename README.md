# ffmpeg

FFmpeg release builds for Entoli.

Builds the pinned upstream tarball (`versions.sh`) into shared libraries for the
targets Entoli ships and publishes them as `ffmpeg-<version>` releases with
`SHA256SUMS`.

Targets: `android-arm64`, `ios-device-arm64`, `ios-simulator-arm64`,
`macos-arm64`, `linux-x64`, `win-x64`.

FFmpeg is LGPL-2.1-or-later. It is configured without GPL or non-free components
(`--disable-gpl --disable-nonfree --disable-version3`) and without programs,
and shipped as shared libraries, so the source offer is the tarball pinned here.
