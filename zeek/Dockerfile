FROM zeek/zeek:9.0@sha256:3e411089767bdcb3c5e6c07c1326d8bbad95a7a5515c7fc345ca48373ca66366

LABEL maintainer="Coding <code@ongoing.today>"

ENV PCAP /pcap
RUN mkdir "${PCAP}"

# The compilers and headers are only needed by zkg to build the Spicy
# analyzers (precompiled .hlto files), so they are purged in the same layer.
# zeek-community-id is not installed: Community ID is built into Zeek since
# 6.0 (community_id_v1), and the plugin no longer compiled. spicy-zip is
# removed again: Zeek 9 has its own ZIP analyzer (ZIP::File is declared twice),
# and loading "packages" failed with it. tests/run.sh checks this.
# hadolint ignore=DL3008
RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get -y install --no-install-recommends \
        cmake \
        g++ \
        libfl-dev \
        libgoogle-perftools-dev \
        libkrb5-dev \
        libpcap0.8-dev \
        libssl-dev \
        make \
        zlib1g-dev && \
    zkg install --force --skiptests zeek/spicy-analyzers && \
    zkg remove --force spicy-zip && \
    apt-get purge -y --auto-remove \
        cmake \
        g++ \
        libfl-dev \
        libgoogle-perftools-dev \
        libkrb5-dev \
        libpcap0.8-dev \
        libssl-dev \
        make \
        zlib1g-dev && \
    rm -rf /usr/local/zeek/var/lib/zkg/clones/package/*/build \
        /usr/local/zeek/var/lib/zkg/scratch && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /output

USER 65534

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/bin/sh", "-c", "/usr/local/zeek/bin/zeek --version || exit 1"]

CMD [ "/bin/bash", "-l" ]
