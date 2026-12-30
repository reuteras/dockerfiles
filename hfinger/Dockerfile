FROM python:3.15-slim@sha256:b70a7fb3e60ceaf202ec9643be7d05cfddd334840ec58c54cda64242d743e41d

LABEL maintainer="Coding <code@ongoing.today>"
ENV DEBIAN_FRONTEND noninteractive
ENV VIRTUAL_ENV=/hfinger/venv
ENV PATH="$VIRTUAL_ENV/bin:$PATH"

USER 0

# Install all OS dependencies for fully functional notebook server
# hadolint ignore=DL3008
RUN apt-get update && apt-get upgrade -yq && apt-get install -yq --no-install-recommends \
    ca-certificates \
    git \
    jq \
    less \
    libmagic1 \
    tshark && \
    git clone https://github.com/CERT-Polska/hfinger.git && \
    apt-get autoremove -y git ca-certificates && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /hfinger

# The dependencies in hfinger's requirements.txt, and setuptools for the
# distutils module, which hfinger imports and Python no longer includes.
# hadolint ignore=DL3013
RUN python3 -m venv $VIRTUAL_ENV && \
    pip3 install --no-cache-dir fnvhash==0.2.1 python-magic==0.4.27 setuptools==84.2.1 && \
    pip3 install --no-cache-dir --no-deps . && \
    rm -rf .git && \
    rm -rf /usr/local/share/man /var/cache/debconf/*-old

USER 65534

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/bin/sh", "-c", "/hfinger/venv/bin/python -c \"import hfinger.analysis\" || exit 1"]
