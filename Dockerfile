# syntax=docker/dockerfile:1.7
# Multi-stage build → compact alpine runtime with the model baked in.
# Upstream tiny-voca is pinned via VOCA_GIT_SHA below.

# ---------------------------------------------------------------------------
# Stage 1: compile (alpine → musl, statically linked binary)
# ---------------------------------------------------------------------------
FROM rust:alpine AS builder

# Pin upstream for reproducible builds
# Override: docker build --build-arg VOCA_GIT_SHA=<sha> .
ARG VOCA_GIT_SHA=03f91ae073fc

RUN apk add --no-cache build-base git

WORKDIR /src

RUN git clone https://github.com/sultson/voca.git /src/voca \
    && cd /src/voca \
    && git checkout "${VOCA_GIT_SHA}"

COPY Cargo.toml Cargo.lock /src/voca-server/
COPY src /src/voca-server/src

WORKDIR /src/voca-server

# Point the path dependency at the cloned upstream
RUN sed -i 's|path = "../voca/crates/tiny-voca"|path = "/src/voca/crates/tiny-voca"|' Cargo.toml \
    && cat Cargo.toml

RUN cargo build --release --locked \
    && strip target/release/voca-server

# ---------------------------------------------------------------------------
# Stage 2: model data (~23 MB) fetched once, copied into the runtime image
# ---------------------------------------------------------------------------
FROM alpine:3.22 AS model

RUN apk add --no-cache curl

RUN mkdir -p /models \
    && curl -fsSL https://github.com/sultson/voca/releases/download/v0.1.0/voca-data.tar.gz \
       | tar -xz -C /models \
    && test -f /models/tiny-voca.safetensors \
    && test -d /models/phonemizer

# ---------------------------------------------------------------------------
# Stage 3: runtime (alpine keeps a shell for docker exec)
# ---------------------------------------------------------------------------
FROM alpine:3.22 AS runtime

RUN addgroup -S -g 1000 voca \
    && adduser -S -D -H -u 1000 -G voca voca

WORKDIR /app

COPY --from=builder /src/voca-server/target/release/voca-server /usr/local/bin/voca-server
COPY --from=model --chown=voca:voca /models /models

USER voca

ENV VOCA_HOME=/models \
    MODELS_DIR=/models \
    HOST=0.0.0.0 \
    PORT=3420 \
    RUST_LOG=voca_server=info,tower_http=info \
    API_KEY= \
    REQUIRE_API_KEY=0 \
    DEFAULT_VOICE=F2

EXPOSE 3420

# busybox wget ships with alpine: no curl / ca-certificates needed for a
# plain-HTTP loopback probe.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:3420/health || exit 1

ENTRYPOINT ["/usr/local/bin/voca-server"]
