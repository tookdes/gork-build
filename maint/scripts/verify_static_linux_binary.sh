#!/usr/bin/env bash
set -euo pipefail

if [[ "$#" -ne 2 ]]; then
  echo "usage: $0 <binary> <linux-x64|linux-arm64|linux-armv7>" >&2
  exit 2
fi

BIN="$1"
PLATFORM="$2"

if [[ ! -s "$BIN" ]]; then
  echo "missing or empty binary: $BIN" >&2
  exit 1
fi

file "$BIN"
HEADER="$(readelf -h "$BIN")"
case "$PLATFORM" in
  linux-x64)
    grep -Eq 'Machine:[[:space:]]+(Advanced Micro Devices X86-64|X86-64)' <<<"$HEADER"
    ;;
  linux-arm64)
    grep -Eq 'Machine:[[:space:]]+AArch64' <<<"$HEADER"
    ;;
  linux-armv7)
    grep -Eq 'Machine:[[:space:]]+ARM' <<<"$HEADER"
    ;;
  *)
    echo "unsupported Linux platform: $PLATFORM" >&2
    exit 2
    ;;
esac

PROGRAM_HEADERS="$(readelf -l "$BIN")"
if grep -Eq 'INTERP|Requesting program interpreter' <<<"$PROGRAM_HEADERS"; then
  echo "$PLATFORM artifact is dynamically linked (PT_INTERP present)" >&2
  exit 1
fi

DYNAMIC="$(readelf -d "$BIN")"
if grep -q '(NEEDED)' <<<"$DYNAMIC"; then
  echo "$PLATFORM artifact has dynamic NEEDED entries" >&2
  exit 1
fi

echo "$PLATFORM: verified static Linux binary with no dynamic interpreter or NEEDED libraries"
