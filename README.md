# docker-tor-browser

Disposable, isolated Tor Browser windows in Docker. Version: **16.0.4**.

```
Dockerfile          build: download, signature and sha256 verification, install
run.sh              launch one instance
configs/            Firefox policies (auto-update, telemetry and language prompt disabled)
keys/               Tor Browser Developers signing key
```

## Usage

```sh
./run.sh work
./run.sh shop --display wayland
./run.sh research --downloads ~/Safe/research --memory 6g
./run.sh tmp -- --private-window
```

Each call starts a separate container. Run as many instances in parallel as you need; each has its own data.

| Option | Default | Description |
| --- | --- | --- |
| `--display` | `auto` | `auto`, `wayland` or `x11` |
| `--downloads DIR` | `~/TorDownloads/<name>` | host directory mounted as `~/Downloads` |
| `--memory SIZE` | `4g` | container memory limit |
| `--rebuild` | | rebuild the image without cache |

Everything after `--` is passed to Tor Browser itself.

## Isolation

- Containers are started with `--rm`: profile, cookies, history and cache are removed on exit.
- Each instance gets its own network `tb-<name>`; containers cannot see each other. Unused `tb-*` networks are removed on the next launch.
- `--cap-drop ALL`, `no-new-privileges`, process and memory limits, `/tmp` on tmpfs.
- Only the downloads directory is mounted and, for graphics, the display socket and Xauthority. Nothing else from the host is visible.
- Downloads go to `~/TorDownloads/<name>` with mode `700`. Files are never opened automatically; check them outside the browser before opening.

## Display

- **Wayland**: if `$WAYLAND_DISPLAY` is set and its socket exists in `$XDG_RUNTIME_DIR`, only that socket is passed through and `MOZ_ENABLE_WAYLAND` is enabled.
- **X11 / XWayland**: uses `$DISPLAY` via `/tmp/.X11-unix` and `$XAUTHORITY` (or `~/.Xauthority`). XWayland sessions work without changes.

## Limitations

- Firefox's content sandbox needs user namespaces, which Docker blocks by default. Tor Browser therefore shows a reduced-protection warning. Weakening seccomp to remove it is not worth the trade-off, so the default is kept.
- In X11 mode the container gets the host's hostname; otherwise the Xauthority cookie will not match.
- Audio and GPU are not passed through.
- Tor traffic from inside the container leaves through the host's NAT.
