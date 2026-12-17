# FFmpeg

KoKo uses one prebuilt FFmpeg for Web asset recordings and SSH X11 sessions
from both native SSH clients and Luna.

- FFmpeg 7.1.5 on Debian trixie.
- Built for `linux/amd64` and `linux/arm64`.
- JPEG frames, H.264/MP4 and VP8/WebM input.
- X11 capture via `x11grab` with cursor rendering and frame progress on `pipe:1`.
- H.264/MP4 remuxing without re-encoding when the recording dimensions are stable.
- Scaling/padding and H.264 encoding with libx264 for WebM or resized recordings.
- MP4 output with fast-start metadata for replay.

Images that copy `/usr/local/bin/ffmpeg` should use Debian trixie and install
`libx264-164`, `libxcb1` and `libxcb-xfixes0`. FFmpeg libraries are statically
linked. Only the file and pipe protocols are enabled.

Each build records a virtual X11 display, checks the frame count reported over
the pipe and decodes an RGB frame from the MP4. Xvfb and xauth stay in the
build stage.

The image is published to `ghcr.io/jumpserver-dev/ffmpeg`.
Tags follow `<ffmpeg-version>-<debian-release>-build-<run-number>.<run-attempt>`,
using GitHub Actions run numbers and attempts to distinguish rebuilds.

The [build workflow](.github/workflows/build-image.yml) publishes both platforms
when the Dockerfile or workflow changes on `main`, or when run manually.
When changing the FFmpeg version, update its download URLs and SHA-256 checksum
in the Dockerfile and `FFMPEG_VERSION` in the workflow together. Update KoKo's
`Dockerfile-base` to consume the new tag after it has been published.
