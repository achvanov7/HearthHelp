#!/bin/sh
set -eu
# iCloud attaches Finder metadata to .app directories under Documents.
# Sign a clean bundle in a temporary folder and copy the signed contents back.
stage=$(mktemp -d)
app="$stage/HearthHelp.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp -X .build/HearthHelp "$app/Contents/MacOS/"
cp -X Resources/Info.plist "$app/Contents/"
cp -X Resources/cards.json Resources/read-table.js Resources/HearthHelp.icns Resources/HearthHand*.png "$app/Contents/Resources/"
codesign --force --sign - "$app"
dest="${1:-HearthHelp.app}"
ditto "$app" "$dest"
codesign --verify "$dest"
# Only the generated staging bundle lives here.
python3 -c 'import shutil, sys; shutil.rmtree(sys.argv[1])' "$stage"
