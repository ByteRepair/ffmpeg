# The FFmpeg source this repository builds. Bumping it is the whole of an
# update.
#
# LGPL-2.1-or-later; built shared and without GPL or non-free components, so
# Entoli can ship it beside the app. The tarball is the source offer; .asc is
# the upstream PGP signature (FFmpeg release signing key).
FFMPEG_VERSION=8.1.4
FFMPEG_URL="https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VERSION.tar.xz"
FFMPEG_SIG_URL="https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VERSION.tar.xz.asc"
FFMPEG_SHA256=8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac
