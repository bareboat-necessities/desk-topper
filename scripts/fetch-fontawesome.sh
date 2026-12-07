#!/usr/bin/env bash
set -euo pipefail

# Refresh the bundled Font Awesome Free fonts in assets/fonts.
# The fonts are committed so that builds, including Debian source package
# builds, work offline. Update FA_VER and FA_SHA256 together.
FA_VER="6.5.2"
FA_SHA256="7c7a0fdcc22deeb36edfa279255d70cf6cea32b15c72a8a799de31aeb92aebe3"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ASSETS_DIR="${ROOT_DIR}/assets/fonts"
TP_DIR="${ROOT_DIR}/third_party/fontawesome"
CACHE_DIR="${ROOT_DIR}/.cache/fontawesome"
TMP_DIR="${CACHE_DIR}/tmp"

mkdir -p "${ASSETS_DIR}" "${TP_DIR}" "${CACHE_DIR}"

ZIP_NAME="fontawesome-free-${FA_VER}-web.zip"
ZIP_URL="https://github.com/FortAwesome/Font-Awesome/releases/download/${FA_VER}/${ZIP_NAME}"
ZIP_PATH="${CACHE_DIR}/${ZIP_NAME}"

echo "[FA] Downloading Font Awesome Free ${FA_VER}"
echo "[FA] ${ZIP_URL}"

curl -fL --retry 3 --retry-delay 2 -o "${ZIP_PATH}" "${ZIP_URL}"
echo "${FA_SHA256}  ${ZIP_PATH}" | sha256sum -c -

rm -rf "${TMP_DIR}"
mkdir -p "${TMP_DIR}"
unzip -q -o "${ZIP_PATH}" -d "${TMP_DIR}"

BASE_DIR="$(find "${TMP_DIR}" -maxdepth 1 -type d -name "fontawesome-free-*-web" | head -n 1)"
if [[ -z "${BASE_DIR}" ]]; then
  echo "[FA] ERROR: Could not find extracted fontawesome-free-*-web directory."
  exit 1
fi

WEBFONTS_DIR="${BASE_DIR}/webfonts"

cp -f "${WEBFONTS_DIR}/fa-solid-900.ttf"  "${ASSETS_DIR}/"
cp -f "${WEBFONTS_DIR}/fa-brands-400.ttf" "${ASSETS_DIR}/"
if [[ -f "${WEBFONTS_DIR}/fa-regular-400.ttf" ]]; then
  cp -f "${WEBFONTS_DIR}/fa-regular-400.ttf" "${ASSETS_DIR}/"
fi

# License
if [[ -f "${BASE_DIR}/LICENSE.txt" ]]; then
  cp -f "${BASE_DIR}/LICENSE.txt" "${TP_DIR}/LICENSE.txt"
fi

cat > "${TP_DIR}/SOURCE.txt" <<EOF
Font Awesome Free ${FA_VER}
Downloaded from: ${ZIP_URL}
SHA-256 of the archive: ${FA_SHA256}
Contains: fa-solid-900.ttf, fa-brands-400.ttf and fa-regular-400.ttf from webfonts/
Fonts are licensed under the SIL Open Font License 1.1; see LICENSE.txt.
EOF

echo "[FA] Installed fonts into ${ASSETS_DIR}"
ls -l "${ASSETS_DIR}/fa-"*.ttf
