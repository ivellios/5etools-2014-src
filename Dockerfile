ARG IMAGE_ID_IMG=ghcr.io/5etools-mirror-3/5etools-2014-img
ARG IMAGE_VERSION=latest
# The asset image is currently amd64-only. Use it only as a file source so
# the final image can still be built for arm64.
ARG ASSET_PLATFORM=linux/amd64
FROM --platform=${ASSET_PLATFORM} ${IMAGE_ID_IMG}:${IMAGE_VERSION} AS image-assets

FROM alpine

RUN apk add --no-cache lighttpd rsync

COPY --from=image-assets /etc/lighttpd/lighttpd.conf /etc/lighttpd/mime-types.conf /etc/lighttpd/
COPY --from=image-assets /var/www/localhost/htdocs/img /var/www/localhost/htdocs/img

COPY . /var/www/localhost/htdocs/

WORKDIR /var/www/localhost/htdocs

CMD ["lighttpd", "-D", "-f", "/etc/lighttpd/lighttpd.conf"]

EXPOSE 80
