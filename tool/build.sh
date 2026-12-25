#!/bin/sh
# Makes a release build: tool/build.sh github | play
set -e
cd "$(dirname "$0")/.."
case "$1" in
  github)
    flutter build apk --release --dart-define=UPDATER=true --target-platform android-arm,android-arm64
    cp build/app/outputs/flutter-apk/app-release.apk build/KaasuWise.apk
    echo "For the GitHub release: build/KaasuWise.apk" ;;
  play)
    flutter build appbundle --release
    echo "For the Play Store: build/app/outputs/bundle/release/app-release.aab" ;;
  *) echo "Use: tool/build.sh github | play"; exit 1 ;;
esac
