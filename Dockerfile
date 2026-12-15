ARG DEBIAN_RELEASE=trixie-slim
ARG TOR_VERSION=16.0.4

FROM debian:${DEBIAN_RELEASE} AS fetch
ARG TOR_VERSION

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl gnupg xz-utils \
    && rm -rf /var/lib/apt/lists/*

COPY keys/tbb-signing-key.asc /tmp/tbb-signing-key.asc

RUN set -eux; \
    base="https://dist.torproject.org/torbrowser/${TOR_VERSION}"; \
    tarball="tor-browser-linux-x86_64-${TOR_VERSION}.tar.xz"; \
    mkdir /verify; \
    cd /verify; \
    curl -fsSLO "${base}/sha256sums-unsigned-build.txt"; \
    curl -fsSLO "${base}/sha256sums-unsigned-build.txt.asc"; \
    curl -fsSLO "${base}/${tarball}"; \
    export GNUPGHOME="$(mktemp -d)"; \
    gpg --batch --import /tmp/tbb-signing-key.asc; \
    gpg --batch --verify sha256sums-unsigned-build.txt.asc sha256sums-unsigned-build.txt; \
    grep " ${tarball}\$" sha256sums-unsigned-build.txt | sha256sum -c -; \
    tar -xJf "${tarball}" -C /opt; \
    rm -rf /verify; \
    test -x /opt/tor-browser/Browser/start-tor-browser

FROM debian:${DEBIAN_RELEASE}
ARG TB_UID=1000
ARG TB_GID=1000

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        file \
        fonts-dejavu-core \
        fonts-liberation2 \
        fonts-noto-color-emoji \
        libasound2t64 \
        libdbus-glib-1-2 \
        libgl1 \
        libegl1 \
        libgtk-3-0t64 \
        libpci3 \
        libx11-xcb1 \
        libxcomposite1 \
        libxdamage1 \
        libxfixes3 \
        libxrandr2 \
        libxt6t64 \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd --gid "${TB_GID}" tor \
    && useradd --create-home --uid "${TB_UID}" --gid tor --shell /bin/sh tor

COPY --from=fetch --chown=${TB_UID}:${TB_GID} /opt/tor-browser /opt/tor-browser
COPY configs/policies.json /opt/tor-browser/Browser/distribution/policies.json

RUN export LD_LIBRARY_PATH="$(find /opt/tor-browser -name '*.so*' -printf '%h\n' | sort -u | paste -sd: -)" \
    && find /opt/tor-browser -type f \( -name '*.so*' -o -name 'firefox*' -o -name 'tor' \) -exec ldd {} + 2>/dev/null \
        | grep 'not found' && exit 1 || true

USER tor
WORKDIR /home/tor
# start-tor-browser sets HOME to the Browser directory, so downloads would land
# there and be lost with the container. Point it at the mounted directory.
RUN mkdir -p /home/tor/Downloads \
    && ln -s /home/tor/Downloads /opt/tor-browser/Browser/Downloads

ENV NO_AT_BRIDGE=1 \
    GTK_A11Y=none

ENTRYPOINT ["/opt/tor-browser/Browser/start-tor-browser"]
