FROM debian:trixie-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        desktop-file-utils dpkg-dev lintian make rpm shellcheck \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
