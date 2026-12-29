#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/artwork v3/campaign/prints
sdk="$(xcrun --sdk macosx --show-sdk-path)"
xcrun clang++ -std=c++17 -O2 -Wno-c++11-narrowing -isysroot "$sdk" -isystem "$sdk/usr/include/c++/v1" \
  -framework CoreGraphics -framework CoreFoundation -framework CoreText -framework ImageIO \
  tools/campaign_art/prints.cpp -o build/artwork/press
build/artwork/press
