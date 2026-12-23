# Marimo

[Marimo](https://marimo.io) in a Docker container.

## Usage

```bash
docker compose up -d
```

Open a browser to [http://127.0.0.1:2718](http://127.0.0.1:2718).

The server runs without an access token, so compose only publishes the port
on `127.0.0.1`. Do not change it to listen on other interfaces.

`OPENAI_API_KEY` is passed to the container. The value in `.env` is a
1Password reference, so start the container with `op run` to resolve it:

```bash
op run --env-file .env -- docker compose up -d
```

To open a notebook other than `app.py`:

```bash
docker compose run --rm --service-ports marimo edit --sandbox --headless \
    --host 0.0.0.0 --port 2718 --no-token other.py
```

## Dependencies

marimo and its dependencies are pinned in `pyproject.toml` and locked in
`uv.lock`. To upgrade, change the pin and run `uv lock`, then rebuild with
`docker compose build`.

## Cleanup

Stop and also remove docker volumes:

```bash
docker compose down --volumes
```
