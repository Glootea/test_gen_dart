#!/bin/sh
set -eu
cd "$(dirname "$0")"
sh build_worker.sh
mkdir -p build/dist/assets
cp web/index.html web/style.css build/dist/
cp assets/OFL.txt build/dist/assets/
cp assets/generation.web.g.dart.js assets/Tinos-Regular.ttf build/dist/assets/
dart tool/react.dart
dart compile js -O2 --no-source-maps lib/main.dart -o build/main.js
cp build/main.js build/dist/
