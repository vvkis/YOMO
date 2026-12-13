#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/swift-build.sh"
yomo_build test -Xswiftc -enable-testing
DIR="$(yomo_build test -Xswiftc -enable-testing --show-bin-path)"
swiftc -parse-as-library -I "$DIR" Tests/Regression.swift "$DIR"/*.o -o "$BUILD_ROOT/regression"
"$BUILD_ROOT/regression" "$@"
