#!/usr/bin/env bash
# Builds the deb and rpm packages into dist/. Run through `make package`.
set -euo pipefail
cd "$(dirname "$0")/.."

name=docker-tor-browser
version=$(<VERSION)
out=$PWD/dist
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
umask 022

# deb
root=$work/deb
make -s install DESTDIR="$root"
doc=$root/usr/share/doc/$name
install -Dm644 packaging/copyright "$doc/copyright"
install -m644 README.md "$doc/README.md"
printf '%s (%s) unstable; urgency=medium\n\n  * Tor Browser %s.\n\n -- %s  %s\n' \
    "$name" "$version" "$version" \
    "Vladislav Tislenko <gentoo@trustcrypt.com>" "$(date -R -r VERSION)" \
    | gzip -9n > "$doc/changelog.gz"
mkdir "$root/DEBIAN"
sed -e "s/@VERSION@/$version/" \
    -e "s/@SIZE@/$(du -sk --exclude=DEBIAN "$root" | cut -f1)/" \
    packaging/control.in > "$root/DEBIAN/control"
(cd "$root" && find usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums)
dpkg-deb --build --root-owner-group -Zxz "$root" "$out/${name}_${version}_all.deb"

# rpm
rpmbuild -bb --define "_topdir $work/rpm" --define "tbversion $version" \
    --define "srcroot $PWD" packaging/$name.spec
cp "$work"/rpm/RPMS/noarch/*.rpm "$out/"

(cd "$out" && sha256sum ./*"$version"*.deb ./*"$version"*.rpm | sed 's, \./, ,' > SHA256SUMS && cat SHA256SUMS)
