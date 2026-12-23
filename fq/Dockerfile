FROM golang:1.27-alpine@sha256:cf2fc05a29c7c40e7e14c6528ed5ca016d2b82daa1104c8004d9679589c7ed4d AS build

WORKDIR /go/src/github.com/wader/fq

ARG BUILD_VERSION
ARG ARCHIVE_URL=https://github.com/wader/fq/archive/

ENV GO111MODULE on
ENV CGO_ENABLED 0

# hadolint ignore=DL3018
RUN apk update && \
    apk add --no-cache \
	build-base \
    	ca-certificates \
	curl \
	git && \
    update-ca-certificates && \
    go install github.com/wader/fq@master

FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

# Alpine security updates the official image does not have yet.
RUN apk upgrade --no-cache

USER 65534

COPY --from=build /go/bin/fq /fq

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/bin/sh", "-c", "/fq --version || exit 1"]

ENTRYPOINT ["/fq", "-cU"]
