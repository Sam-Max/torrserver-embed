#!/usr/bin/env bash
# Build TorrServer as a shared library.
# Env: TORRSERVER_TAG (MatriX.152), ARCHES ("arm arm64" | "host"), NDK_TOOLCHAIN (required for Android), OUT (dist/)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TORRSERVER_TAG="${TORRSERVER_TAG:-MatriX.152}"
ARCHES="${ARCHES:-arm arm64}"
OUT="${OUT:-$ROOT/dist}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

if [[ "$ARCHES" != "host" && -z "${NDK_TOOLCHAIN:-}" ]]; then
  echo "NDK_TOOLCHAIN (path to .../toolchains/llvm/prebuilt/linux-x86_64/bin) is required" >&2
  exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/torrserver-build.XXXXXX")"
trap 'chmod -R u+w "$WORK" 2>/dev/null || true; rm -rf "$WORK"' EXIT

git -c advice.detachedHead=false clone -q --depth 1 --branch "$TORRSERVER_TAG" https://github.com/YouROK/TorrServer.git "$WORK/src"
cd "$WORK/src"
for p in "$ROOT"/patches/*.patch; do
  echo "applying $(basename "$p")"
  git apply "$p"
done
mkdir -p server/mobile/torrserverkit/cshared
cp "$ROOT/wrapper/main.go" server/mobile/torrserverkit/cshared/main.go
cd server/mobile/torrserverkit/cshared

LDFLAGS="-s -w -checklinkname=0 -X server/version.Version=${TORRSERVER_TAG}"
export GOFLAGS=-mod=mod

for arch in $ARCHES; do
  case "$arch" in
    arm)   export GOOS=android GOARCH=arm GOARM=7 CGO_ENABLED=1 CC="$NDK_TOOLCHAIN/armv7a-linux-androideabi21-clang"; name=libtorrserver-android-arm.so ;;
    arm64) export GOOS=android GOARCH=arm64 CGO_ENABLED=1 CC="$NDK_TOOLCHAIN/aarch64-linux-android21-clang"; name=libtorrserver-android-arm64.so ;;
    host)  unset GOOS GOARCH GOARM CC; export CGO_ENABLED=1; name=libtorrserver-linux-host.so ;;
    *) echo "unknown arch: $arch" >&2; exit 1 ;;
  esac
  echo "building $name"
  go build -buildmode=c-shared -tags=nosqlite -trimpath -ldflags="$LDFLAGS" -o "$OUT/$name" .
  rm -f "$OUT/${name%.so}.h"
done

cd "$OUT"
sha256sum libtorrserver-*.so > SHA256SUMS
cat SHA256SUMS
