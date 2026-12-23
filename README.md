# <img src="assets/docker-tor-browser.svg" width="40" align="top" alt=""> docker-tor-browser

[![ci](https://github.com/keklick1337/docker-tor-browser/actions/workflows/ci.yml/badge.svg)](https://github.com/keklick1337/docker-tor-browser/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/keklick1337/docker-tor-browser?label=Tor%20Browser&color=555)](https://github.com/keklick1337/docker-tor-browser/releases/latest)

Disposable, isolated Tor Browser windows in Docker. Close the window and the profile, cookies and history are gone; only the downloads directory stays.

The image is built on your machine at the first start: Tor Browser comes from torproject.org, and its signature and checksum are verified.

## Install

Packages are on the [releases page](https://github.com/keklick1337/docker-tor-browser/releases/latest). They pull in Docker and work on x86_64 and arm64.

**Debian, Ubuntu**

```sh
sudo apt install ./docker-tor-browser_*_all.deb
```

**Fedora, openSUSE**

```sh
sudo dnf install ./docker-tor-browser-*.noarch.rpm
sudo zypper install --allow-unsigned-rpm ./docker-tor-browser-*.noarch.rpm
```

**Gentoo**, from [kek-overlay](https://github.com/keklick1337/kek-overlay/tree/main/www-client/docker-tor-browser):

```sh
sudo eselect repository add kek-overlay git https://github.com/keklick1337/kek-overlay.git
sudo emaint sync -r kek-overlay
echo 'www-client/docker-tor-browser ~amd64' | sudo tee -a /etc/portage/package.accept_keywords/docker-tor-browser
sudo emerge www-client/docker-tor-browser
```

**From source**: `sudo make install`, or run `./run.sh` from the checkout. Needs bash, coreutils and Docker; `docker-buildx` and `notify-send` are recommended.

Docker must be running and available to your user:

```sh
sudo systemctl enable --now docker      # OpenRC: rc-update add docker default && rc-service docker start
sudo usermod -aG docker "$USER"         # then log in again
```

Members of the `docker` group effectively have root access to the host.

## Usage

Start **Tor Browser (Docker)** from the application menu, or:

```sh
docker-tor-browser
docker-tor-browser work
docker-tor-browser research --downloads ~/Safe/research --memory 6g
docker-tor-browser tmp -- --private-window
```

The first start takes a few minutes while the image is built. Each call starts a separate container, and any number can run in parallel.

| Option | Default | Description |
| --- | --- | --- |
| `name` | new network, `default` downloads | instance name |
| `--display` | `auto` | `auto`, `wayland` or `x11` |
| `--downloads DIR` | `~/TorDownloads/<name>` | host directory mounted as `Downloads` |
| `--memory SIZE` | `4g` | container memory limit |
| `--rebuild` | | rebuild the image without cache |

Everything after `--` is passed to Tor Browser. `TOR_DOWNLOADS` changes the base downloads directory.

Save files to the suggested `Downloads` directory: anything saved elsewhere is removed with the container.

## Isolation

- The container is removed on exit, together with the profile, cookies, history and cache.
- Each name gets its own network `tb-<name>`; instances with different names cannot see each other. Unused networks are removed on the next launch.
- `--cap-drop ALL`, `no-new-privileges`, process and memory limits, `/tmp` on tmpfs.
- Only the downloads directory and the display socket (plus Xauthority on X11) are mounted.
- Sessions started without a name share `~/TorDownloads/default`. Use names to keep downloads apart.

## Limitations

- Firefox's content sandbox needs user namespaces, which Docker blocks by default, so Tor Browser shows a reduced-protection warning. Weakening seccomp to remove it is not worth the trade-off.
- X11 does not isolate clients from each other: the browser can observe other windows. Prefer Wayland.
- On SELinux systems label separation is turned off for the container, because it blocks the display socket.
- In X11 mode the container gets the host's hostname; otherwise the Xauthority cookie does not match.
- Audio and GPU are not passed through.

## Development

```sh
make lint       # shellcheck, desktop-file-validate
make test       # starts the browser on a virtual display
make package    # deb and rpm in dist/, built in a container
```

Releases follow Tor Browser versions:

```sh
make bump
version=$(cat VERSION)
git commit -am "Tor Browser $version" && git tag "v$version" && git push origin main "v$version"
```

The tag runs the tests and publishes the packages. Then add the new version to the overlay.

## License

[MIT](LICENSE). This project is not affiliated with or endorsed by The Tor Project. Tor and the Tor Browser logo are trademarks of The Tor Project; the icon is a greyscale version of that logo.
