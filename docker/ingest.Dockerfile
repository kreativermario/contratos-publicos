# Context is ./ingest ; the shared core package arrives as a named build context.
#   docker compose build ingest
FROM ghcr.io/astral-sh/uv:0.13.13@sha256:b22461f453ec935bce4a4c3f81f6a0b108868936a28d19ba268187a561bb27af AS uv

FROM python:3.13-alpine@sha256:bf12ecc0bea3f171d55145dd02c78b5eeb09f30ee2ac9cc2b4c9e4e8f5e30741 AS build
COPY --from=uv /uv /bin/uv
WORKDIR /src
ENV UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    UV_NO_CACHE=1
COPY --from=core . ./core
COPY . ./ingest
# musllinux wheels exist for psycopg-binary and pydantic-core, so no toolchain needed
RUN uv venv /venv \
 && VIRTUAL_ENV=/venv uv pip install --require-hashes -r ingest/requirements.txt \
 && VIRTUAL_ENV=/venv uv pip install --no-deps --no-build-isolation ./core ./ingest

FROM python:3.13-alpine@sha256:bf12ecc0bea3f171d55145dd02c78b5eeb09f30ee2ac9cc2b4c9e4e8f5e30741
RUN adduser -D -u 10001 -h /home/app app
COPY --from=build /venv /venv
ENV PATH="/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    HOME=/home/app \
    WORKDIR=/data
# A fresh named volume inherits ownership from the image path it mounts over,
# so creating /data as uid 10001 here avoids needing a root init container.
RUN mkdir -p /data && chown 10001:10001 /data
WORKDIR /app
USER 10001
# multi-hundred-MB year files land in /data, a volume - never the read-only rootfs
ENTRYPOINT ["python", "-m", "contratos_ingest"]
CMD ["all"]
