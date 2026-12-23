#!/usr/bin/env bash
# Starts the packaged launcher on a virtual X display and checks the running
# browser: version, policies, and that downloads reach the host directory.
# usage: tests/smoke.sh [launcher]
set -euo pipefail
cd "$(dirname "$0")/.."

launcher=${1:-./run.sh}
id=dtb-smoke-$$
display=$((RANDOM % 1000 + 1000))
tmp=$(mktemp -d)

cleanup() {
    docker ps -q --filter "network=tb-$id" | xargs -r docker stop -t 2 >/dev/null
    docker stop -t 2 "$id-x" >/dev/null 2>&1 || true
    docker network rm "tb-$id" >/dev/null 2>&1 || true
    rm -rf "$tmp"
}
trap cleanup EXIT

docker build -q -t dtb-smoke-x - >/dev/null <<'D'
FROM alpine
RUN apk add --no-cache xvfb xprop xwininfo python3
D
mkdir -p "$tmp/downloads"
docker run -d --rm --name "$id-x" -v /tmp/.X11-unix:/tmp/.X11-unix dtb-smoke-x \
    Xvfb ":$display" -screen 0 1280x800x24 -ac -nolisten tcp >/dev/null
for _ in {1..50}; do [[ -S /tmp/.X11-unix/X$display ]] && break; sleep 0.2; done

env -u WAYLAND_DISPLAY DISPLAY=":$display" XAUTHORITY=/nonexistent \
    "$launcher" "$id" --display x11 --downloads "$tmp/downloads" \
    -- --verbose -marionette --remote-allow-system-access >"$tmp/log" 2>&1 &
pid=$!

container=
for _ in {1..600}; do
    container=$(docker ps -q --filter "network=tb-$id")
    [[ -n $container ]] && break
    kill -0 "$pid" 2>/dev/null || { cat "$tmp/log"; exit 1; }
    sleep 1
done
[[ -n $container ]] || { cat "$tmp/log"; exit 1; }

if ! docker run --rm -i --network "container:$container" dtb-smoke-x \
    python3 - "$(<VERSION)" < tests/probe.py; then
    tail -50 "$tmp/log"
    exit 1
fi
[[ $(<"$tmp/downloads/probe.txt") == ok ]] || { echo "download did not reach the host"; exit 1; }

docker exec "$id-x" sh -c "
    for w in \$(xwininfo -root -tree -display :$display | grep -o '0x[0-9a-f]*'); do
        xprop -display :$display -id \$w WM_CLASS 2>/dev/null || true
    done" | grep STRING | sort -u | tee "$tmp/class"
grep -q '"docker-tor-browser"' "$tmp/class" || { echo "window class does not match the desktop file"; exit 1; }
echo "smoke test passed"
