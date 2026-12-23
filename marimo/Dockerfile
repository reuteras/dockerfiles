# Python version is capped at 3.14 in .github/dependabot.yml and pyproject.toml
FROM python:3.14.11-slim-trixie@sha256:f184ac0582d6fbb935f7398493e0e2dc0a378afb0ee0ce9fe9cf42529e419f76

LABEL org.opencontainers.image.title="marimo" \
      org.opencontainers.image.description="marimo notebook editor in sandbox mode" \
      org.opencontainers.image.authors="Coding <code@ongoing.today>" \
      org.opencontainers.image.source="https://github.com/reuteras/dockerfiles"

# uv installs the locked dependencies and is needed at runtime for --sandbox
COPY --from=ghcr.io/astral-sh/uv:0.13.9@sha256:d3b601f0c7b118bc1753febf7c41cc80981df678445e0254284eecf84db79a7d /uv /uvx /bin/

RUN apt-get -y update && \
    apt-get -y upgrade && \
    useradd -m -u 1000 marimo && \
    mkdir /data && \
    chown marimo:marimo /data && \
    rm -rf /var/lib/apt/lists/*

ENV PATH="/home/marimo/.venv/bin:$PATH" \
    UV_COMPILE_BYTECODE=1 \
    UV_PYTHON_DOWNLOADS=never

WORKDIR /home/marimo
USER 1000

# Dependencies are pinned in pyproject.toml and locked in uv.lock.
# The uv cache dir is created here so the compose volume mounted on it is
# owned by marimo, not root.
COPY --chown=1000:1000 pyproject.toml uv.lock ./
RUN uv sync --locked --no-install-project --no-cache && \
    mkdir -p /home/marimo/.cache/uv

WORKDIR /data

EXPOSE 2718

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD ["python", "-c", "import sys, urllib.request; sys.exit(urllib.request.urlopen('http://127.0.0.1:2718/health', timeout=3).status != 200)"]

ENTRYPOINT ["marimo"]
CMD ["edit", "--sandbox", "--headless", "--host", "0.0.0.0", "--port", "2718", "--no-token", "app.py"]
