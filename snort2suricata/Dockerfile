FROM golang:1.27.5-alpine@sha256:373193bcdbf03ded14f4fce730caddd5fd877bebf719d7829c50a75589e45c8d AS build

WORKDIR /src
COPY go.mod go.sum convert.go ./

# Static binary, so the runtime stage needs no Go toolchain.
RUN CGO_ENABLED=0 go build -trimpath -o convert .

FROM alpine:3.25.0@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc

# Alpine security updates the official image does not have yet.
RUN apk upgrade --no-cache

# Same path as before: run.sh mounts rule.txt into /go/src/app.
WORKDIR /go/src/app
COPY --from=build /src/convert /go/src/app/convert

USER 65534

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/bin/sh", "-c", "/go/src/app/convert --help || exit 1"]

CMD ["/go/src/app/convert"]
