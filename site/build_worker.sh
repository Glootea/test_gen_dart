#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p build
worker=generation.web.g.dart
dart compile js -O2 --no-source-maps "lib/$worker" -o "build/$worker.js"
dart compile wasm "lib/$worker" -o "build/$worker.wasm"
cp "build/$worker.js" "build/$worker.mjs" "build/$worker.wasm" assets/
