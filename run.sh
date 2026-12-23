#!/usr/bin/env bash
set -euo pipefail

# Packages install this file to /usr/lib and symlink it into /usr/bin.
here=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
TOR_VERSION=$(<"$here/VERSION")
readonly here TOR_VERSION
readonly IMAGE="tor-browser:${TOR_VERSION}"
readonly APP_ID=docker-tor-browser

# Started from a menu there is no terminal, so messages go to the desktop.
notify() {
    if [[ ! -t 2 ]] && command -v notify-send >/dev/null; then
        notify-send -a "Tor Browser (Docker)" -i "$APP_ID" "Tor Browser (Docker)" "$*" || true
    fi
}

die() {
    printf 'error: %s\n' "$*" >&2
    notify "$*"
    exit 1
}

usage() {
    cat <<EOF
usage: ${0##*/} [name] [options] [-- tor-browser-args...]

  name               instance name [a-z0-9_-], selects network and downloads dir
                     (default: a new network, downloads in "default")
  --display MODE     auto | wayland | x11   (default: auto)
  --downloads DIR    host dir mounted as ~/Downloads
                     (default: \${TOR_DOWNLOADS:-\$HOME/TorDownloads}/<name>)
  --memory SIZE      container memory limit (default: 4g)
  --rebuild          build image without cache
  --version          print the Tor Browser version
EOF
}

case ${1:-} in
    -h|--help) usage; exit 0 ;;
    --version) printf '%s\n' "$TOR_VERSION"; exit 0 ;;
esac

if [[ $# -eq 0 || $1 == -* ]]; then
    name=default-$(date +%s)-$$
    downloads_name=default
else
    name=$1
    downloads_name=$1
    shift
fi
[[ $name =~ ^[a-z0-9][a-z0-9_-]{0,31}$ ]] || die "invalid instance name: $name"

display=auto
downloads=""
memory=4g
build_args=()

while [[ $# -gt 0 ]]; do
    case $1 in
        --display)   display=${2:?--display needs a value}; shift 2 ;;
        --downloads) downloads=${2:?--downloads needs a value}; shift 2 ;;
        --memory)    memory=${2:?--memory needs a value}; shift 2 ;;
        --rebuild)   build_args+=(--no-cache); shift ;;
        --)          shift; break ;;
        *)           break ;;
    esac
done
tb_args=("$@")

[[ $EUID -ne 0 ]] || die "do not run as root; add your user to the docker group instead"
command -v docker >/dev/null || die "docker is not installed"
security_options=$(docker info --format '{{json .SecurityOptions}}' 2>/dev/null) \
    || die "cannot reach the Docker daemon: start the service and add your user to the docker group"

uid=$(id -u)
gid=$(id -g)
runtime_dir=${XDG_RUNTIME_DIR:-/run/user/$uid}
container_runtime=/run/user/$uid

case $display in
    auto|wayland)
        if [[ -n ${WAYLAND_DISPLAY:-} && -S $runtime_dir/$WAYLAND_DISPLAY ]]; then
            mode=wayland
        elif [[ $display == wayland ]]; then
            die "no Wayland socket at $runtime_dir/${WAYLAND_DISPLAY:-<WAYLAND_DISPLAY unset>}"
        else
            mode=x11
        fi
        ;;
    x11) mode=x11 ;;
    *)   die "unknown --display mode: $display" ;;
esac

display_args=()
if [[ $mode == wayland ]]; then
    display_args+=(
        --tmpfs "$container_runtime:rw,nosuid,nodev,mode=700,uid=$uid,gid=$gid"
        -v "$runtime_dir/$WAYLAND_DISPLAY:$container_runtime/$WAYLAND_DISPLAY"
        -e XDG_RUNTIME_DIR="$container_runtime"
        -e WAYLAND_DISPLAY="$WAYLAND_DISPLAY"
        -e GDK_BACKEND=wayland
        -e MOZ_ENABLE_WAYLAND=1
    )
else
    [[ ${DISPLAY:-} == :* ]] || die "X11 mode needs a local DISPLAY (got: ${DISPLAY:-unset})"
    display_num=${DISPLAY#:}
    display_num=${display_num%%.*}
    [[ -S /tmp/.X11-unix/X$display_num ]] || die "no X socket for $DISPLAY in /tmp/.X11-unix"

    display_args+=(
        -v /tmp/.X11-unix:/tmp/.X11-unix:ro
        -e DISPLAY="$DISPLAY"
        -e GDK_BACKEND=x11
        --hostname "$(uname -n)"
    )
    xauth=${XAUTHORITY:-$HOME/.Xauthority}
    if [[ -f $xauth ]]; then
        display_args+=(
            -v "$(readlink -f "$xauth"):/run/xauth:ro"
            -e XAUTHORITY=/run/xauth
        )
    fi
fi

downloads=${downloads:-${TOR_DOWNLOADS:-$HOME/TorDownloads}/$downloads_name}
# shellcheck disable=SC2174  # only the instance directory has to be private
mkdir -p -m 700 "$downloads"
downloads=$(readlink -f "$downloads")

# SELinux forbids containers to connect to the host display socket.
security_args=()
if [[ $security_options == *name=selinux* ]]; then
    security_args+=(--security-opt label=disable)
fi

docker image inspect "$IMAGE" >/dev/null 2>&1 \
    || notify "Building the Tor Browser $TOR_VERSION image. The first start takes a few minutes."
docker build "${build_args[@]}" \
    --build-arg TB_UID="$uid" \
    --build-arg TB_GID="$gid" \
    -t "$IMAGE" "$here" \
    || die "image build failed; run '${0##*/}' in a terminal for details"

# Networks outlive their --rm containers and would exhaust Docker's address pools.
# Prune skips networks in use; create ours only after the build, right before run.
network="tb-$name"
docker network prune --force --filter label=app=tor-browser >/dev/null
docker network inspect "$network" >/dev/null 2>&1 \
    || docker network create --label app=tor-browser "$network" >/dev/null

printf 'instance=%s display=%s network=%s downloads=%s\n' \
    "$name" "$mode" "$network" "$downloads" >&2

exec docker run --rm --init \
    --network "$network" \
    --cap-drop ALL \
    --security-opt no-new-privileges:true \
    "${security_args[@]}" \
    --pids-limit 1024 \
    --memory "$memory" \
    --shm-size 1g \
    --tmpfs /tmp:rw,nosuid,nodev,size=512m \
    -v "$downloads:/home/tor/Downloads" \
    "${display_args[@]}" \
    "$IMAGE" "${tb_args[@]}" --class "$APP_ID" --name "$APP_ID"
