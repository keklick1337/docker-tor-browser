Name:           docker-tor-browser
Version:        %{tbversion}
Release:        1
Summary:        Disposable Tor Browser sessions in Docker
License:        MIT
URL:            https://github.com/keklick1337/docker-tor-browser
BuildArch:      noarch
# Built on Debian; gzip keeps the package readable for every rpm version.
%global _binary_payload w9.gzdio
%global _docdir /usr/share/doc

Requires:       bash
Requires:       coreutils
Requires:       hicolor-icon-theme
Requires:       (docker-cli or docker-ce-cli or docker)
Requires:       (moby-engine or docker-ce or docker)
Recommends:     (docker-buildx or docker-buildx-plugin)
Recommends:     /usr/bin/notify-send

%description
Starts Tor Browser in a throwaway container with its own network. The
profile, cookies and history are removed when the window is closed, only
the downloads directory is kept on the host.

The image is built locally on the first start: Tor Browser is downloaded
from torproject.org and its signature is verified.

%install
make -C %{srcroot} -s install DESTDIR=%{buildroot}
install -Dm644 %{srcroot}/README.md %{buildroot}/usr/share/doc/%{name}/README.md
install -Dm644 %{srcroot}/LICENSE %{buildroot}/usr/share/licenses/%{name}/LICENSE

%files
/usr/bin/%{name}
/usr/lib/%{name}
/usr/share/applications/%{name}.desktop
/usr/share/icons/hicolor/*/apps/%{name}.*
%doc /usr/share/doc/%{name}
%license /usr/share/licenses/%{name}
