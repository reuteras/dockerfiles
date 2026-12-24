FROM golang:1.27.5-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS build

WORKDIR /src
COPY go.mod go.sum convert.go ./

# Static binary, so the runtime stage needs no Go toolchain.
RUN CGO_ENABLED=0 go build -trimpath -o convert .

FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

# Alpine security updates the official image does not have yet.
RUN apk upgrade --no-cache

# Same path as before: run.sh mounts rule.txt into /go/src/app.
WORKDIR /go/src/app
COPY --from=build /src/convert /go/src/app/convert

USER 65534

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/bin/sh", "-c", "/go/src/app/convert --help || exit 1"]

CMD ["/go/src/app/convert"]
