#!/bin/bash
# Assemble already-tested artifacts from the six Debian jobs and the
# Windows job into a verified release directory.
set -euo pipefail
shopt -s nullglob

source "$(dirname "$0")/debian-version.sh"

artifacts=${1:?artifact directory required}
output=${2:?output directory required}
repository=${GITHUB_REPOSITORY:-bareboat-necessities/desk-topper}
source_commit=$(git rev-parse HEAD)
source_epoch=$(git show -s --format=%ct "$source_commit")
source_version=$(dpkg-parsechangelog -S Version)
tag="v$source_version"
if [ "${GITHUB_REF_TYPE:-}" = tag ] && [ "${GITHUB_REF_NAME:-}" != "$tag" ]; then
    echo "Release tag must match debian/changelog: expected $tag, found ${GITHUB_REF_NAME:-unset}" >&2
    exit 1
fi

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
stage_args=()
for suite in bookworm trixie; do
    mkdir "$scratch/$suite"
    stage_args+=(--suite-dir "$suite=$scratch/$suite")
    package_version="$source_version$(debian_version_suffix "$suite" "$source_epoch")"
    for arch in amd64 arm64 armhf; do
        directory="$artifacts/desk-topper_${suite}_${arch}"
        stem="desk-topper_${package_version}_${arch}"
        builds=("$directory"/*.deb)
        buildinfo=("$directory"/*.buildinfo)
        expected_count=1
        if [ "$arch" = amd64 ]; then
            expected_count=2
        fi
        package="$directory/$stem.deb"
        if [ "${#builds[@]}" -ne "$expected_count" ] || [ "${#buildinfo[@]}" -ne 1 ] ||
            [ ! -f "$package" ] ||
            [ "${buildinfo[0]:-}" != "$directory/$stem.buildinfo" ]; then
            echo "Unexpected package or .buildinfo filenames for $suite/$arch ($stem)" >&2
            exit 1
        fi
        if [ "$(dpkg-deb -f "$package" Package)" != desk-topper ] ||
            [ "$(dpkg-deb -f "$package" Architecture)" != "$arch" ] ||
            [ "$(dpkg-deb -f "$package" Version)" != "$package_version" ]; then
            echo "Package metadata disagrees with the build target $suite/$arch ($stem)" >&2
            exit 1
        fi
        checksum=$(sha256sum "$package")
        size=$(stat -c %s "$package")
        if ! grep -Fqx " ${checksum%% *} $size $stem.deb" "${buildinfo[0]}"; then
            echo "Package digest or size disagrees with the .buildinfo for $suite/$arch ($stem)" >&2
            exit 1
        fi
        cp "$package" "$scratch/$suite/"
        stage_args+=(--asset "${buildinfo[0]}")
        debug=("$directory"/dbgsym/desk-topper-dbgsym_"${package_version}_${arch}".*deb)
        if [ "${#debug[@]}" -eq 1 ]; then
            mkdir -p "$scratch/$suite/dbgsym"
            cp "${debug[0]}" "$scratch/$suite/dbgsym/"
        fi
        if [ "$arch" = amd64 ]; then
            source_package="$directory/desk-topper-src_${package_version}_all.deb"
            if [ "$(dpkg-deb -f "$source_package" Package)" != desk-topper-src ] ||
                [ "$(dpkg-deb -f "$source_package" Architecture)" != all ] ||
                [ "$(dpkg-deb -f "$source_package" Version)" != "$package_version" ]; then
                echo "Source package metadata disagrees with the $suite build target" >&2
                exit 1
            fi
            # GitHub renames '+' in asset names, but the .dsc names its source
            # archive, so ship the pair in one tar that keeps their filenames.
            source_payload="$scratch/source-$suite"
            dpkg-deb -x "$source_package" "$source_payload"
            source_name="desk-topper_${package_version}_debian-source"
            mkdir "$scratch/$source_name"
            for extension in dsc tar.xz; do
                cp "$source_payload/usr/src/desk-topper/desk-topper_${package_version}.$extension" \
                    "$scratch/$source_name/"
            done
            if ! dpkg-source -x "$scratch/$source_name/desk-topper_${package_version}.dsc" \
                "$scratch/extract-$suite" >/dev/null ||
                [ "$(dpkg-parsechangelog -l "$scratch/extract-$suite/debian/changelog" -S Version)" != "$package_version" ]; then
                echo "Debian source files in $source_package do not extract at $package_version" >&2
                exit 1
            fi
            tar --create --file "$scratch/$source_name.tar" --directory "$scratch" \
                --sort=name --format=gnu --mtime="@$source_epoch" --owner=0 --group=0 \
                --numeric-owner --mode=u=rw,go=r,a+X "$source_name"
            stage_args+=(--asset "$scratch/$source_name.tar")
            cp "$source_package" "$scratch/$suite/"
        fi
    done
done

windows=("$artifacts"/windows-x64/desk-topper-*-windows-x64.zip)
if [ "${#windows[@]}" -ne 1 ]; then
    echo "Expected one Windows portable zip in $artifacts/windows-x64" >&2
    exit 1
fi
stage_args+=(--asset "${windows[0]}")

python3 ci/debian_release.py stage \
    --repository "$repository" --tag "$tag" --source-commit "$source_commit" \
    --require-package desk-topper --require-package desk-topper-src \
    "${stage_args[@]}" --output "$output"
