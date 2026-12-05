#!/bin/bash
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
SDK="$(xcrun --show-sdk-path)"
KINC="$SDK/System/Library/Frameworks/Kernel.framework/Headers"

rm -rf "$DIR/MMIOShift.kext" "$DIR/mmioshift"
mkdir -p "$DIR/MMIOShift.kext/Contents/MacOS"
cp "$DIR/Info.plist" "$DIR/MMIOShift.kext/Contents/Info.plist"

echo "Building MMIOShift.kext..."
clang++ -arch x86_64 -std=c++14 -mkernel -nostdlib -lkmod -lkmodc++ \
    -Xlinker -kext -Xlinker -export_dynamic \
    -mmacosx-version-min=13.0 \
    -isysroot "$SDK" \
    -I"$KINC" \
    -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
    -fno-builtin -fno-exceptions -fno-rtti -fapple-kext \
    -O2 \
    "$DIR/MMIOShiftKext.cpp" \
    -o "$DIR/MMIOShift.kext/Contents/MacOS/MMIOShift"

codesign --force --sign - "$DIR/MMIOShift.kext"

echo "Building mmioshift CLI..."
clang++ -arch x86_64 -mmacosx-version-min=13.0 -isysroot "$SDK" -O2 \
    -framework IOKit -framework CoreFoundation \
    "$DIR/mmioshift.mm" -o "$DIR/mmioshift"

codesign --force --sign - "$DIR/mmioshift"
echo "Done!"
