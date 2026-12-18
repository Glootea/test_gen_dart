#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
worker=generation.web.g.dart
dart compile js -O2 --no-source-maps "lib/$worker" -o "build/$worker.js"
mkdir -p assets
cp "build/$worker.js" assets/
