#!/bin/zsh
# Compila Tapa, la instala en ~/Applications y la abre.
set -euo pipefail
cd "${0:A:h}"
xcodebuild -quiet -project Tapa.xcodeproj -scheme Tapa -configuration Release -derivedDataPath build build
pkill -x Tapa && sleep 2 || true
mkdir -p ~/Applications
ditto build/Build/Products/Release/Tapa.app ~/Applications/Tapa.app
open ~/Applications/Tapa.app
