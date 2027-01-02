# 视界 MPV 服务端镜像。程序是编好放进来的（build.sh 从 VisionMPV-Server-*.tar.gz 解到 dist/）。
FROM alpine:3.24

ARG TARGETARCH
ARG VERSION

LABEL org.opencontainers.image.title="VisionMPV Server" \
      org.opencontainers.image.description="视界 MPV 服务端：海报墙、网盘、STRM、直播，手机和电视连上就能用" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.source="https://github.com/sunweike/VisionMPV" \
      org.opencontainers.image.documentation="https://github.com/sunweike/VisionMPV/tree/main/docker"

COPY dist/${TARGETARCH}/ /app/
COPY entrypoint.sh /app/entrypoint.sh

# apk list: name, version and licence of every Alpine package in the image.
RUN apk add --no-cache ca-certificates tzdata ffmpeg su-exec \
 && apk list -I > /app/licenses/ALPINE-PACKAGES.txt \
 && chmod 0755 /app/vision-server /app/entrypoint.sh \
 && mkdir -p /data/config /media

ENV VISION_DOCKER=1 \
    VISION_ADDR=:17889 \
    VISION_CONFIG_DIR=/data/config \
    TZ=Asia/Shanghai \
    PUID=1000 \
    PGID=100

WORKDIR /app
VOLUME /data/config
EXPOSE 17889
STOPSIGNAL SIGTERM
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD wget -q -T 4 -O /dev/null "http://127.0.0.1:${VISION_ADDR##*:}/api/v1/health" || exit 1

ENTRYPOINT ["/app/entrypoint.sh"]
