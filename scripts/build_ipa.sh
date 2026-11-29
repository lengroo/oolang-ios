#!/usr/bin/env bash
# 在 macOS 上出未签名 ipa：xcodegen 生成工程 -> xcodebuild archive（不签名）-> 打 Payload 包。
# 用法: ./scripts/build_ipa.sh [输出目录]
set -euo pipefail

cd "$(dirname "$0")/.."
OUT="${1:-build}"

command -v xcodegen >/dev/null 2>&1 || { echo "[!] 先装 XcodeGen: brew install xcodegen"; exit 1; }
command -v xcodebuild >/dev/null 2>&1 || { echo "[!] 没有 Xcode"; exit 1; }

xcodegen generate

rm -rf "$OUT"
mkdir -p "$OUT"

xcodebuild \
  -project Oolong.xcodeproj \
  -scheme Oolong \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -archivePath "$OUT/Oolong.xcarchive" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  archive

mkdir -p "$OUT/Payload"
cp -R "$OUT/Oolong.xcarchive/Products/Applications/Oolong.app" "$OUT/Payload/"
(cd "$OUT" && zip -qry Oolong-unsigned.ipa Payload)

echo "[+] $OUT/Oolong-unsigned.ipa"
