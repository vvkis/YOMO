#!/usr/bin/env bash
# Shared SwiftPM scratch space for local builds and regression checks.
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKSPACE="$(cd "$PROJECT_DIR/.." && pwd)"
export TMPDIR="$WORKSPACE/tmp"
BUILD_ROOT="${YOMO_BUILD_ROOT:-$TMPDIR/yomo-build}"
export CLANG_MODULE_CACHE_PATH="$BUILD_ROOT/modules"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"
mkdir -p "$BUILD_ROOT"
cd "$PROJECT_DIR"

yomo_build() {
    local output="$1"
    shift
    swift build -c release --scratch-path "$BUILD_ROOT/$output" \
        --cache-path "$BUILD_ROOT/cache" --config-path "$BUILD_ROOT/config" \
        --security-path "$BUILD_ROOT/security" "$@"
}
