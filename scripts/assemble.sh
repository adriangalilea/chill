#!/bin/sh
# Bundle assembly for the `bundle` task, the one build of the app a release
# signs and a development install runs, so the two can never diverge.
#   scripts/assemble.sh <destination.app>     (VERSION in the environment)
# Two Mach-Os in one bundle: chill (app + CLI, the bundle's executable) and
# chilld (the root daemon) beside it in Contents/MacOS, which is where the
# launchd plist's BundleProgram points. The plist is stamped into
# Contents/Library/LaunchDaemons, the one place SMAppService.daemon reads.
# BUNDLE_ID names the app: the release's by default, or the development
# build's, `garden.untitled.chill.dev` (`hq ship install --dev chill` asks for
# it), which is "chill Dev", standing beside the release in /Applications, with
# its daemon `garden.untitled.chilld.dev` and its own log
# (Sources/ChillKit/Identity.swift). Demo has no privileged component.
# CONFIG picks the SwiftPM build to bundle (release, or debug).
# Assembled by hand (no Xcode).
set -e
dest="$1"
[ -n "$dest" ] || { echo "usage: scripts/assemble.sh <destination.app>"; exit 1; }
[ -n "$VERSION" ] || { echo "VERSION is not set"; exit 1; }
id="${BUNDLE_ID:-garden.untitled.chill}"
config="${CONFIG:-release}"
case "$id" in
garden.untitled.chill) variant=release name=chill daemon=garden.untitled.chilld root=chill ;;
garden.untitled.chill.dev) variant=dev name="chill Dev" daemon=garden.untitled.chilld.dev root=chill-dev ;;
garden.untitled.chill.demo) variant=demo name="chill Demo" ;;
*) echo "Unknown chill bundle id: $id" >&2; exit 1 ;;
esac
if [ "$variant" = demo ] && [ -e "$dest" ]; then
    echo "Demo requires a fresh destination" >&2
    exit 1
fi
mkdir -p "$dest/Contents/MacOS" "$dest/Contents/Resources"
ditto ".build/$config/chill" "$dest/Contents/MacOS/chill"
if [ "$variant" != demo ]; then
    mkdir -p "$dest/Contents/Library/LaunchDaemons"
    ditto ".build/$config/chilld" "$dest/Contents/MacOS/chilld"
    sed -e "s|__DAEMON__|$daemon|g" -e "s|__ROOT__|$root|g" launchd/daemon.plist.in > "$dest/Contents/Library/LaunchDaemons/$daemon.plist"
fi
# What the packages it links open at run time (swift-utils' words and icons).
# A program that misses one stops the first time it reads it.
cp -R ".build/$config/"*.bundle "$dest/Contents/Resources/"
ditto Resources/Assets.car "$dest/Contents/Resources/Assets.car"
ditto Resources/chill.icns "$dest/Contents/Resources/chill.icns"
sed -e "s|__VERSION__|$VERSION|g" -e "s|__BUNDLE_ID__|$id|g" -e "s|__NAME__|$name|g" -e "s|__VARIANT__|$variant|g" launchd/Info.plist.in > "$dest/Contents/Info.plist"
