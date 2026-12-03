#!/usr/bin/env bash
set -euo pipefail

if [[ "$#" -ne 1 ]]; then
  echo "usage: $0 <linux-x64|linux-arm64|linux-armv7|darwin-x64|darwin-arm64>" >&2
  exit 2
fi

PLATFORM="$1"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
RG_VER="15.0.0"
FD_VER=""
RG_TRIPLE=""
RG_SHA=""
FD_TRIPLE=""
FD_SHA=""

case "$PLATFORM" in
  linux-x64)
    RG_TRIPLE="x86_64-unknown-linux-musl"
    RG_SHA="253ad0fd5fef0d64cba56c70dccdacc1916d4ed70ad057cc525fcdb0c3bbd2a7"
    FD_VER="10.4.2"
    FD_TRIPLE="x86_64-unknown-linux-musl"
    FD_SHA="e3257d48e29a6be965187dbd24ce9af564e0fe67b3e73c9bdcd180f4ec11bdde"
    ;;
  linux-arm64)
    # 15.2.0 provides a static ARM64 Linux asset.
    RG_VER="15.2.0"
    RG_TRIPLE="aarch64-unknown-linux-musl"
    RG_SHA="800b1e7206afe799dfb5a6901f23147cfaabe0e52210538100f61e86e1740915"
    FD_VER="10.4.2"
    FD_TRIPLE="aarch64-unknown-linux-musl"
    FD_SHA="f32d3657473fba74e2600babc8db0b93420d51169223b7e8143b2ed55d8fd9e8"
    ;;
  linux-armv7)
    RG_TRIPLE="armv7-unknown-linux-musleabihf"
    RG_SHA="e6fdbe890704c49d694538357f1819202163cab27e75c1ec5da8bf7c83eebaf0"
    ;;
  darwin-x64)
    RG_TRIPLE="x86_64-apple-darwin"
    RG_SHA="44128c733d127ddbda461e01225a68b5f9997cfe7635242a797f645ca674a71a"
    FD_VER="10.3.0"
    FD_TRIPLE="x86_64-apple-darwin"
    FD_SHA="50d30f13fe3d5914b14c4fff5abcbd4d0cdab4b855970a6956f4f006c17117a3"
    ;;
  darwin-arm64)
    RG_TRIPLE="aarch64-apple-darwin"
    RG_SHA="98bb2e61e7277ba0ea72d2ae2592497fd8d2940934a16b122448d302a6637e3b"
    FD_VER="10.4.2"
    FD_TRIPLE="aarch64-apple-darwin"
    FD_SHA="623dc0afc81b92e4d4606b380d7bc91916ba7b97814263e554d50923a39e480a"
    ;;
  *)
    echo "unsupported platform: $PLATFORM" >&2
    exit 2
    ;;
esac

ROOT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/gork-bundled-tools/${PLATFORM}"
mkdir -p "$ROOT"

sha256_check() {
  local expected="$1" file="$2"
  local actual
  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$file" | awk '{print $1}')"
  else
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  fi
  if [[ "$actual" != "$expected" ]]; then
    echo "SHA-256 mismatch for $file" >&2
    echo "expected: $expected" >&2
    echo "actual:   $actual" >&2
    exit 1
  fi
}

fetch_tar_binary() {
  local url="$1" expected="$2" binary_name="$3" stem="$4"
  local archive="$ROOT/${stem}.tar.gz"
  local extract="$ROOT/${stem}"
  curl -fsSL --retry 5 --retry-delay 2 --retry-all-errors -o "$archive" "$url"
  sha256_check "$expected" "$archive"
  rm -rf "$extract"
  mkdir -p "$extract"
  tar -xzf "$archive" -C "$extract"
  local bin
  bin="$(find "$extract" -type f -name "$binary_name" -print | head -1)"
  if [[ -z "$bin" || ! -f "$bin" ]]; then
    echo "could not find $binary_name in $archive" >&2
    exit 1
  fi
  if [[ "$PLATFORM" == linux-* ]]; then
    bash "$SCRIPT_DIR/verify_static_linux_binary.sh" "$bin" "$PLATFORM" >&2
  fi
  chmod +x "$bin"
  printf '%s\n' "$bin"
}

RG_PATH="$(fetch_tar_binary   "https://github.com/BurntSushi/ripgrep/releases/download/${RG_VER}/ripgrep-${RG_VER}-${RG_TRIPLE}.tar.gz"   "$RG_SHA" rg "ripgrep-${RG_VER}-${RG_TRIPLE}")"

if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "GROK_TOOLS_BUNDLE_RG_PATH=$RG_PATH" >> "$GITHUB_ENV"
  echo "GROK_SHELL_BUNDLE_RG_PATH=$RG_PATH" >> "$GITHUB_ENV"
else
  echo "GROK_TOOLS_BUNDLE_RG_PATH=$RG_PATH"
  echo "GROK_SHELL_BUNDLE_RG_PATH=$RG_PATH"
fi

if [[ -n "$FD_VER" ]]; then
  FD_PATH="$(fetch_tar_binary     "https://github.com/sharkdp/fd/releases/download/v${FD_VER}/fd-v${FD_VER}-${FD_TRIPLE}.tar.gz"     "$FD_SHA" fd "fd-v${FD_VER}-${FD_TRIPLE}")"
  if [[ -n "${GITHUB_ENV:-}" ]]; then
    echo "GROK_TOOLS_BUNDLE_FD_PATH=$FD_PATH" >> "$GITHUB_ENV"
  else
    echo "GROK_TOOLS_BUNDLE_FD_PATH=$FD_PATH"
  fi
fi

echo "prepared pinned bundled search tools for $PLATFORM" >&2
