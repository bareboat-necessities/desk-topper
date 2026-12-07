#!/bin/bash
# Install built packages into a clean Debian container and smoke-test them.
#
#   docker run --rm -v "$PWD":/src -w /src debian:bookworm ci/test-deb.sh ./dist/desk-topper_*.deb
#
# The runtime package is installed with its official Debian dependencies, then
# desk-topper runs on a virtual X display with an empty configuration folder:
# it must copy and load the packaged JSON layout and register the bundled
# Font Awesome fonts. If the desk-topper-src companion for the same version is
# next to the runtime package, it is installed and its source is extracted.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

runtime=${1:?runtime .deb required}
version=$(dpkg-deb -f "$runtime" Version)
architecture=$(dpkg --print-architecture)
source_package="$(dirname "$runtime")/desk-topper-src_${version#*:}_all.deb"
source_options=()
if [ -f "$source_package" ]; then
    source_options=("$source_package" dpkg-dev)
fi

apt-get update -qq
apt-get install -y -qq --no-install-recommends "$@" "${source_options[@]}" xvfb >/dev/null

set -x
test "$(dpkg-query -W -f '${Version} ${Architecture}' desk-topper)" = "$version $architecture"
test "$(dpkg-query -S /usr/bin/desk-topper)" = 'desk-topper: /usr/bin/desk-topper'
test -x /usr/bin/desk-topper
test -f /usr/share/desk-topper/desk-topper.json
for font in fa-solid-900 fa-brands-400 fa-regular-400; do
    test -s "/usr/share/desk-topper/fonts/$font.ttf"
done
test -f /usr/share/doc/desk-topper/copyright
desk-topper --help | grep -q -- '--fullscreen'
set +x

if [ "${#source_options[@]}" -ne 0 ]; then
    test "$(dpkg-query -W -f '${Architecture} ${Version}' desk-topper-src)" = "all $version"
    scratch=$(mktemp -d)
    dpkg-source -x "/usr/src/desk-topper/desk-topper_${version#*:}.dsc" "$scratch/source"
    test -f "$scratch/source/meson.build"
    test -s "$scratch/source/assets/fonts/fa-solid-900.ttf"
    test "$(dpkg-parsechangelog -l "$scratch/source/debian/changelog" -S Version)" = "$version"
    rm -rf "$scratch"
    echo "desk-topper-src $version installed and extracted with dpkg-source -x"
fi

# Run the installed launcher with a fresh user configuration on Xvfb.
home=$(mktemp -d)
log="$home/desk-topper.log"
Xvfb :99 -screen 0 1280x800x24 -nolisten tcp >"$home/xvfb.log" 2>&1 &
xvfb=$!
app=
cleanup() {
    [ -z "$app" ] || kill "$app" 2>/dev/null || true
    kill "$xvfb" 2>/dev/null || true
}
trap cleanup EXIT
for _ in $(seq 1 60); do
    [ -e /tmp/.X11-unix/X99 ] && break
    sleep 1
done

# Start outside the source checkout: the launcher prefers ./assets/fonts, and
# the installed fonts must be the ones it registers.
(cd "$home" && exec env -i PATH=/usr/bin:/bin HOME="$home" XDG_CONFIG_HOME="$home/.config" \
    XDG_RUNTIME_DIR="$home" DISPLAY=:99 NO_AT_BRIDGE=1 GSETTINGS_BACKEND=memory \
    desk-topper) >"$log" 2>&1 &
app=$!
# Emulated architectures start slowly; wait until the layout is loaded.
for _ in $(seq 1 180); do
    grep -q 'Loading config file' "$log" && break
    kill -0 "$app" 2>/dev/null || break
    sleep 1
done
sleep 3
cat "$log"
kill -0 "$app"   # still running
grep -Fq "Loading config file: $home/.config/desk-topper/desk-topper.json" "$log"
cmp "$home/.config/desk-topper/desk-topper.json" /usr/share/desk-topper/desk-topper.json
if grep -E 'Falling back|Unable to|Failed to|FontRegistry|not registered|CRITICAL' "$log"; then
    echo "desk-topper reported a problem at startup" >&2
    exit 1
fi
echo "desk-topper $version ($architecture) started with the packaged layout and fonts"
