FROM debian:trixie-slim AS build
ARG APT_MIRROR=http://deb.debian.org
RUN set -ex \
    && sed -i "s@http://.*.debian.org@${APT_MIRROR}@g" /etc/apt/sources.list.d/debian.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential pkg-config nasm xz-utils ca-certificates curl \
        libx264-dev libxcb1-dev libxcb-xfixes0-dev xvfb xauth \
    && rm -rf /var/lib/apt/lists/*

# Debian mirrors the byte-identical upstream archive on its CDN.
RUN set -ex \
    && for url in \
        https://deb.debian.org/debian/pool/main/f/ffmpeg/ffmpeg_7.1.5.orig.tar.xz \
        https://ffmpeg.org/releases/ffmpeg-7.1.5.tar.xz; do \
        if curl --fail --location --retry 5 --retry-all-errors \
            --connect-timeout 30 --max-time 180 --retry-max-time 600 \
            --output /tmp/ffmpeg.tar.xz "${url}" \
            && echo 'de668509caf9e35e3cd162473441fdb29538c6d96ed080292b3cf9e6fc5d558f  /tmp/ffmpeg.tar.xz' \
                | sha256sum -c -; then \
            exit 0; \
        fi; \
    done \
    && exit 1

# Web recordings use JPEG, H.264/MP4 or VP8/WebM. X11 supplies raw frames via XCB.
RUN set -ex \
    && mkdir /tmp/ffmpeg \
    && tar -xf /tmp/ffmpeg.tar.xz -C /tmp/ffmpeg --strip-components=1 \
    && cd /tmp/ffmpeg \
    && ./configure --disable-everything --disable-autodetect --disable-network \
        --disable-doc --disable-debug --disable-ffplay --disable-ffprobe \
        --disable-swresample --disable-postproc --disable-shared --enable-static \
        --enable-small --enable-ffmpeg --enable-gpl --enable-libx264 \
        --enable-avdevice --enable-libxcb --enable-libxcb-xfixes --enable-indev=xcbgrab \
        --enable-protocol=file,pipe --enable-demuxer=concat,image2,mov,matroska \
        --enable-parser=mjpeg,h264,vp8 --enable-decoder=mjpeg,h264,vp8,rawvideo \
        --enable-encoder=libx264,rawvideo --enable-muxer=mp4,rawvideo \
        --enable-filter=scale,format,null,pad,setsar --enable-swscale \
    && make -j2 ffmpeg \
    && install -m 755 -s ffmpeg /usr/local/bin/ffmpeg

# Verify KoKo's first-frame progress signal and decode the resulting MP4.
RUN set -eu; \
    timeout 30 xvfb-run -n 99 -s "-screen 0 64x64x24 -nolisten tcp" \
        ffmpeg -loglevel error -probesize 32 -analyzeduration 0 -progress pipe:1 \
        -f x11grab -framerate 8 -video_size 64x64 -i :99 -frames:v 2 -filter_threads 1 \
        -c:v libx264 -threads 1 -tune zerolatency -pix_fmt yuv420p -movflags +faststart \
        /tmp/test.mp4 > /tmp/progress; \
    grep -qx 'frame=2' /tmp/progress; \
    ffmpeg -loglevel error -threads 1 -i /tmp/test.mp4 -frames:v 1 -filter_threads 1 \
        -pix_fmt rgb24 -threads 1 -f rawvideo /tmp/frame.rgb; \
    test "$(stat -c %s /tmp/frame.rgb)" -eq "$((64 * 64 * 3))"

FROM debian:trixie-slim

LABEL org.opencontainers.image.source=https://github.com/jumpserver-dev/ffmpeg
LABEL org.opencontainers.image.description="Prebuilt FFmpeg for JumpServer Web and X11 recordings"

RUN set -ex \
    && apt-get update \
    && apt-get install -y --no-install-recommends libx264-164 libxcb1 libxcb-xfixes0 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /usr/local/bin/ffmpeg /usr/local/bin/ffmpeg
RUN ffmpeg -hide_banner -version

ENTRYPOINT ["/usr/local/bin/ffmpeg"]
CMD ["-hide_banner", "-version"]
