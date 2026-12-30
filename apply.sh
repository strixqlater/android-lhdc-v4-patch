#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# 사용법: ./apply.sh <LineageOS 소스 최상위 폴더> [--revert]
# 모든 패치가 깨끗하게 적용되는지 먼저 확인하고, 하나라도 안 맞으면 아무것도 바꾸지 않습니다.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
TOP="${1:?사용법: ./apply.sh <LineageOS 소스 최상위 폴더> [--revert]}"
TOP="$(cd "$TOP" && pwd)"
MODE="${2:-}"
REPO=https://gitlab.com/savitech-lhdc/savitech-lhdc-codec-aosp-q100r20.git
BRANCH=lhdc_aosp_q100r20_encoder
COMMIT=014aede3c1e784b5ca7027480244e2f972daa65a
MD5=117c5944a61e4d2ed82cff32a2c0b9fa
DEST="$TOP/external/liblhdc"

PROJECTS=(packages/modules/Bluetooth packages/apps/Settings frameworks/base bionic)
patch_of() { echo "$HERE/patches/${1//\//_}.patch"; }

for p in "${PROJECTS[@]}"; do
  [ -d "$TOP/$p" ] || { echo "폴더가 없습니다: $TOP/$p"; exit 1; }
done

if [ "$MODE" = "--revert" ]; then
  for p in "${PROJECTS[@]}"; do git -C "$TOP/$p" apply -R --check "$(patch_of "$p")"; done
  for p in "${PROJECTS[@]}"; do git -C "$TOP/$p" apply -R "$(patch_of "$p")"; echo "되돌림: $p"; done
  echo "external/liblhdc 는 남겨 두었습니다. 필요 없으면 직접 지우세요: $DEST"
  exit 0
elif [ -n "$MODE" ]; then
  echo "알 수 없는 옵션: $MODE"; exit 1
fi

[ ! -e "$DEST" ] || { echo "이미 있습니다: $DEST"; exit 1; }
for p in "${PROJECTS[@]}"; do
  git -C "$TOP/$p" apply --check "$(patch_of "$p")" || { echo "패치가 맞지 않습니다: $p"; exit 1; }
done

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# 필요한 폴더만 받습니다.
git clone --quiet --depth 1 --filter=blob:none --no-checkout --branch "$BRANCH" "$REPO" "$TMP/src"
[ "$(git -C "$TMP/src" rev-parse HEAD)" = "$COMMIT" ] || { echo "인코더 저장소가 바뀌었습니다. 확인이 필요합니다."; exit 1; }
git -C "$TMP/src" sparse-checkout set external/liblhdc
git -C "$TMP/src" checkout --quiet "$BRANCH"
SO="$TMP/src/external/liblhdc/libs/arm64-v8a/liblhdc.so"
SUM="$( (md5sum "$SO" 2>/dev/null || md5 -r "$SO") | cut -d' ' -f1)"
[ "$SUM" = "$MD5" ] || { echo "liblhdc.so 체크섬이 다릅니다: $SUM"; exit 1; }

cp -R "$TMP/src/external/liblhdc" "$DEST"
cp "$HERE/external_liblhdc/Android.bp" "$DEST/Android.bp"
for p in "${PROJECTS[@]}"; do git -C "$TOP/$p" apply "$(patch_of "$p")"; echo "적용: $p"; done
echo "완료. 인코더: $DEST"
