FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS builder

LABEL maintainer="Coding <code@ongoing.today>"

ENV DEBIAN_FRONTEND=noninteractive
# Perl settings -n to don't to tests
ENV UID=1000
ENV GID=1000

WORKDIR /src

SHELL ["/bin/bash", "-eo", "pipefail", "-c"]
# hadolint ignore=DL3008
RUN apt-get update -yqq && \
    apt-get install -yqq --no-install-recommends \
        autoconf \
        automake \
        bison \
        build-essential \
        ca-certificates \
        flex \
        gettext \
        git \
        libjson-c-dev \
        libmaxminddb-dev \
        libnuma-dev \
        libpcap-dev \
        libpcre2-dev \
        librrd-dev \
        libtool \
        pkg-config

RUN git clone https://github.com/ntop/nDPI.git

WORKDIR /src/nDPI

RUN ./autogen.sh && \
    ./configure --prefix=/opt && \
    make && \
    make install && \
    apt-get remove -y \
        build-essential && \
    apt-get clean && \
    apt-get autoclean && \
    rm -rf /var/lib/apt/lists/* && \
    rm -rf /usr/share/doc && \
    rm -rf /usr/local/share/man /var/cache/debconf/*-old

FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

WORKDIR /pcap
ENV PATH="$PATH:/opt/bin"

# Only the programs and the shared library: no headers, static lib or pkgconfig.
COPY --from=builder /opt/bin /opt/bin
COPY --from=builder /opt/lib/libndpi.so* /opt/lib/

SHELL ["/bin/bash", "-eo", "pipefail", "-c"]
# ndpiReader has libndpi built in; libpcap is its only other runtime library.
# hadolint ignore=DL3008
RUN apt-get update -yqq && \
    apt-get upgrade -yqq && \
    apt-get install -yqq --no-install-recommends \
        libpcap0.8t64 && \
    apt-get clean && \
    apt-get autoclean && \
    rm -rf /var/lib/apt/lists/* && \
    rm -rf /usr/share/doc && \
    rm -rf /usr/local/share/man /var/cache/debconf/*-old

USER 65534

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["test", "-x", "/opt/bin/ndpiReader"]

CMD ["/bin/bash"]
