#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/artwork
sdk="$(xcrun --sdk macosx --show-sdk-path)"
xcrun clang++ -std=c++17 -O2 -isysroot "$sdk" -isystem "$sdk/usr/include/c++/v1" \
  -framework CoreGraphics -framework CoreFoundation -framework CoreText -framework ImageIO \
  tools/campaign_art/corona.cpp -o build/artwork/corona
build/artwork/corona
