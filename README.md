# desk-topper (gtkmm / C++ / Debian)

Two-page 5×3 tile dashboard using bundled Font Awesome 6 Free webfonts.

## Debian deps
```bash
sudo apt update
sudo apt install -y \
  meson ninja-build pkg-config \
  libgtkmm-3.0-dev libfontconfig1-dev \
  curl unzip # python3
```

## Fetch FA6 webfonts
```bash
./scripts/fetch-fontawesome.sh
```

## Build & run
```bash
meson setup build
meson compile -C build
./build/desk-topper
```

## Icon configuration
The launcher reads JSON config from `~/.config/desk-topper/desk-topper.json` by default on Linux (or the path in `DESK_TOPPER_CONFIG`). On Windows it uses `%LOCALAPPDATA%\\desk-topper\\desk-topper.json`. If that file is missing, it falls back to the packaged `desk-topper.json` installed under `share/desk-topper/desk-topper.json` so a default layout is shown. The config uses a top-level `pages` array (each entry is a list of icon definitions). A sample config matching the BBN launcher format is in `assets/desk-topper.json` for reference/copying. The `fa` field is required and should be a Font Awesome icon name.
