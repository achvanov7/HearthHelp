#!/bin/sh
set -eu

mode=$1
make_command=$2
notes_file=${3:-}
repo=achvanov7/HearthHelp
version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

case "$version" in
    ''|*[!0-9.]*) fail "Invalid app version: $version" ;;
esac

tag="v$version"
package_name="HearthHelp-$version"
asset_name="$package_name-Mac.zip"
output_dir=.build/release

if [ "$mode" = publish ]; then
    [ -z "$(git status --porcelain)" ] || fail "Commit the release changes and clean the working tree first."
    commit=$(git rev-parse HEAD)
    tagged_commit=$(gh api "repos/$repo/commits/refs/tags/$tag" --jq .sha) ||
        fail "Push $tag to $repo and verify your GitHub CLI login."
    [ "$commit" = "$tagged_commit" ] || fail "The remote tag $tag does not point to HEAD."
    if gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
        fail "A release for $tag already exists on $repo."
    fi
    if [ -n "$notes_file" ]; then
        [ -f "$notes_file" ] && [ -r "$notes_file" ] || fail "Cannot read release notes: $notes_file"
        set -- --notes-file "$notes_file"
    else
        set -- --generate-notes
    fi
fi

# Build outside Documents to avoid Finder metadata on the signed bundle.
stage=$(mktemp -d "${TMPDIR:-/tmp}/HearthHelp-release.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
trap 'exit 1' HUP INT TERM
package="$stage/$package_name"
archive="$stage/$asset_name"
mkdir -p "$package/Extension"
"$make_command" build "APP=$package/HearthHelp.app"
cp -X README.md HearthHelp-Labels.png "$package/"
cp -X Extension/manifest.json Extension/rows.js Extension/hand.js "$package/Extension/"

ditto -c -k --norsrc --keepParent "$package" "$archive"
unzip -tq "$archive"
ditto -x -k --norsrc "$archive" "$stage/unpacked"
unpacked="$stage/unpacked/$package_name"
diff -qr "$package" "$unpacked"
[ -x "$unpacked/HearthHelp.app/Contents/MacOS/HearthHelp" ] ||
    fail "HearthHelp is not executable after extraction."
codesign --verify --strict "$unpacked/HearthHelp.app"
cmp Resources/Info.plist "$unpacked/HearthHelp.app/Contents/Info.plist"

mkdir -p "$output_dir"
cp -X "$archive" "$output_dir/$asset_name"
printf 'Verified %s\n' "$output_dir/$asset_name"

if [ "$mode" = publish ]; then
    [ "$(git rev-parse HEAD)" = "$commit" ] && [ -z "$(git status --porcelain)" ] ||
        fail "The checkout changed during the build."
    gh release create "$tag" "$archive" --repo "$repo" --verify-tag --title "HearthHelp $version" "$@"

    checksum=$(shasum -a 256 "$archive")
    expected_digest="sha256:${checksum%% *}"
    release_url=$(gh api "repos/$repo/releases/tags/$tag" --jq "
        select(.draft == false and .tag_name == \"$tag\")
        | select(any(.assets[]; .name == \"$asset_name\" and .state == \"uploaded\" and .digest == \"$expected_digest\"))
        | .html_url")
    [ -n "$release_url" ] || fail "Could not verify the published ZIP for $tag. Inspect it with gh release view."
    printf 'Verified release %s\n' "$release_url"
fi
