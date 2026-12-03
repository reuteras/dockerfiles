FROM golang:1.27.4-alpine@sha256:70bd7ddea8b6cbe5d6943cde279d6b67feb10cc924fb9100d1d8757c1575b280 AS build

WORKDIR /src
COPY go.mod go.sum convert.go ./

# Static binary, so the runtime stage needs no Go toolchain.
RUN CGO_ENABLED=0 go build -trimpath -o convert .

FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

# Alpine security updates the official image does not have yet.
RUN apk upgrade --no-cache

# Same path as before: run.sh mounts rule.txt into /go/src/app.
WORKDIR /go/src/app
COPY --from=build /src/convert /go/src/app/convert

USER 65534

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/bin/sh", "-c", "/go/src/app/convert --help || exit 1"]

CMD ["/go/src/app/convert"]
