#!/bin/bash
# Package the tested source tree as Debian source files and an installable .deb.
set -euo pipefail

output=${1:?artifact directory required}
# The source package is made from HEAD while dpkg-buildpackage uses the working
# tree; refuse source edits and untracked package inputs so both packages hold
# the same source. Meson installs every file in assets/fonts, so untracked files
# there count even when Git ignores them.
git_() { git -c safe.directory="$PWD" "$@"; }
if [ -n "$(git_ status --porcelain --untracked-files=no -- . ':!debian/changelog')" ] ||
    [ -n "$(git_ ls-files --others --exclude-standard -- src third_party debian meson.build)" ] ||
    [ -n "$(git_ ls-files --others -- assets)" ]; then
    echo "Commit or discard source changes and untracked inputs before building desk-topper-src" >&2
    exit 1
fi
version=$(dpkg-parsechangelog -S Version)
stem="desk-topper_${version#*:}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

tree="$work/desk-topper"
mkdir "$tree"
git -c safe.directory="$PWD" archive --format=tar HEAD | tar -xf - -C "$tree"
install -m 644 debian/changelog "$tree/debian/changelog"
(cd "$work" && dpkg-source -b desk-topper)

package="$work/package"
source_files=("$work/$stem.dsc" "$work/$stem.tar.xz")
install -d "$package/DEBIAN" "$package/usr/src/desk-topper" "$package/usr/share/doc/desk-topper-src"
install -m 644 "${source_files[@]}" "$package/usr/src/desk-topper/"
install -m 644 debian/copyright "$package/usr/share/doc/desk-topper-src/"
gzip -n -9 < debian/changelog > "$package/usr/share/doc/desk-topper-src/changelog.gz"
cat > "$package/DEBIAN/control" <<CONTROL
Package: desk-topper-src
Source: desk-topper
Version: $version
Architecture: all
Section: devel
Priority: optional
Maintainer: $(dpkg-parsechangelog -S Maintainer)
Homepage: https://github.com/bareboat-necessities/desk-topper
Description: Debian source files for desk-topper
 This package installs the Debian source description and archive for the
 desk-topper tile launcher under /usr/src/desk-topper/.
CONTROL

mkdir -p "$output"
dpkg-deb --root-owner-group --build "$package" "$output/desk-topper-src_${version#*:}_all.deb"
install -m 644 "${source_files[@]}" "$output/"
