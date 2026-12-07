# desk-topper (gtkmm / C++ / Debian)

Touch-friendly tile launcher desktop: pages of 5×3 large icon tiles, drawn
with the bundled Font Awesome 6 Free fonts and configured in JSON.

## Install on Debian

Debian 12 (Bookworm) and 13 (Trixie) packages for `amd64`, `arm64` and
`armhf` are attached to each [GitHub release](https://github.com/bareboat-necessities/desk-topper/releases)
and distributed through the [EmbarcOS Debian repository](https://github.com/EmbarcOS/embarcos-repo-deb).
Pick the file for your suite (`deb12u1` for Bookworm, `deb13u1` for Trixie)
and architecture (`dpkg --print-architecture`). GitHub shows `.` in place of
each `+` of the Debian version in the file name, for example
`desk-topper_0.4.0.deb12u1.202612072300_arm64.deb`. Then:

```bash
sudo apt install ./desk-topper_0.4.0?deb12u1?*_arm64.deb
desk-topper --fullscreen --no-decorations
```

`desk-topper-src` installs the matching Debian source files under
`/usr/src/desk-topper/`; unpack them with `dpkg-source -x`.

## Build from source

```bash
sudo apt update
sudo apt install -y meson ninja-build pkg-config \
  libgtkmm-3.0-dev libfontconfig-dev
meson setup build
meson compile -C build
./build/desk-topper
```

Options: `--fullscreen`, `--no-decorations`, `--skip-taskbar`.

The Font Awesome Free 6.5.2 fonts are committed in `assets/fonts` (SIL OFL
1.1, see `third_party/fontawesome`), so builds work offline.
`./scripts/fetch-fontawesome.sh` refreshes them from a pinned, checksummed
release archive.

### Debian packages

`debian/` holds native Debian packaging. To build a package for the Debian
release you run, from the repository root:

```bash
docker run --rm -v "$PWD":/src -w /src debian:bookworm ci/build-deb.sh
docker run --rm -v "$PWD":/src -w /src debian:bookworm ci/test-deb.sh ./dist/desk-topper_*.deb
```

## Icon configuration
The launcher reads JSON config from `~/.config/desk-topper/desk-topper.json` by default on Linux (or the path in `DESK_TOPPER_CONFIG`). On Windows it uses `%LOCALAPPDATA%\\desk-topper\\desk-topper.json`. If that file is missing, it falls back to the packaged `desk-topper.json` installed under `share/desk-topper/desk-topper.json` so a default layout is shown. The config uses a top-level `pages` array (each entry is a list of icon definitions). A sample config matching the BBN launcher format is in `assets/desk-topper.json` for reference/copying. The `fa` field is required and should be a Font Awesome icon name.

## Releases

CI (`.github/workflows/build.yml`) builds and install-tests the six Debian
targets (Bookworm and Trixie × amd64, arm64, armhf) in official Debian
containers, plus a portable Windows zip. Each Debian version is the
`debian/changelog` version, the suite revision and the UTC minute of the
tagged commit, for example `0.4.0+deb12u1+202612072300`.

To release:

1. In one pull request, set the new version in `debian/changelog` and
   `meson.build`, and the matching `release_tag` (`vX.Y.Z`) in
   `embarcos-pkg.json`.
2. After it is merged, tag that commit on `main` with `vX.Y.Z` and push the
   tag. CI stages and verifies every package, creates a draft release, uploads
   the packages, `.buildinfo` files, debug symbols, the Windows zip and one
   `*_debian-source.tar` per suite, then `SHA256SUMS` and
   `debian-packages.json`, and publishes the release.

Each `*_debian-source.tar` holds the suite's `.dsc` and `.tar.xz` under their
original names, since GitHub renames `+` in asset names to `.`:

```bash
tar -xf desk-topper_0.4.0.deb12u1.*_debian-source.tar
dpkg-source -x desk-topper_*_debian-source/desk-topper_*.dsc
```

A failed publish can be re-run: identical assets are reused, a draft receives
missing assets, and changed bytes need a new version.
