#!/bin/sh
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

TARGET_DIR="${CARGO_TARGET_DIR:-$ROOT/target}"
case "$TARGET_DIR" in
    /*) ;;
    *) TARGET_DIR="$ROOT/$TARGET_DIR" ;;
esac
mkdir -p "$TARGET_DIR"

RUNNER="$TARGET_DIR/kogen-spec-runner"
STAMP="$TARGET_DIR/kogen-spec-runner.stamp"
WANT=$(cksum spec/runner.rs)
HAVE=""
if [ -f "$STAMP" ]; then
    HAVE=$(cat "$STAMP")
fi
if [ ! -x "$RUNNER" ] || [ "$HAVE" != "$WANT" ]; then
    TMP_RUNNER="$RUNNER.$$.tmp"
    rustc --edition 2024 spec/runner.rs -o "$TMP_RUNNER"
    mv "$TMP_RUNNER" "$RUNNER"
    printf '%s\n' "$WANT" > "$STAMP"
fi

KOGEN_SPEC_ROOT="$ROOT" KOGEN_SPEC_TARGET_DIR="$TARGET_DIR" "$RUNNER"
printf 'spec checks: all ok\n'
