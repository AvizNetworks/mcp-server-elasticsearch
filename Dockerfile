# Copyright Elasticsearch B.V. and contributors
# SPDX-License-Identifier: Apache-2.0

# To create a multi-arch image, run:
# docker buildx build --platform linux/amd64,linux/arm64 --tag elasticsearch-core-mcp-server .

FROM rust:1.89@sha256:c50cd6e20c46b0b36730b5eb27289744e4bb8f32abc90d8c64ca09decf4f55ba AS builder

WORKDIR /app

COPY Cargo.toml Cargo.lock ./

# Cache dependencies
RUN mkdir -p ./src/bin && \
    echo "pub fn main() {}" > ./src/bin/elasticsearch-core-mcp-server.rs && \
    cargo build --release

COPY src ./src/

RUN cargo build --release

#--------------------------------------------------------------------------------------------------

# Aviz fork divergence: wolfi-base now requires Chainguard registry auth to
# pull even :latest, which breaks anonymous CI/dev builds with a 403 — switched
# to Debian, which matches the glibc toolchain the binary above is built with.
# trixie, the same release rust:1.89 builds on; bookworm's zlib/glibc carry critical CVEs.
FROM debian:trixie-slim

# perl-base: unfixed Debian CRITICAL CVEs, and the server never runs Perl.
RUN apt-get update && \
    apt-get install -y --no-install-recommends libssl3t64 ca-certificates && \
    apt-get purge -y --allow-remove-essential perl-base && \
    rm -rf /var/lib/apt/lists/*

COPY --from=builder /app/target/release/elasticsearch-core-mcp-server /usr/local/bin/elasticsearch-core-mcp-server

# Fail the build, not the container, if a shared library is missing.
RUN ["/usr/local/bin/elasticsearch-core-mcp-server", "--help"]

ENV CONTAINER_MODE=true

EXPOSE 8080/tcp
ENTRYPOINT ["/usr/local/bin/elasticsearch-core-mcp-server"]
