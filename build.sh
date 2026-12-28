set -euo pipefail
export MACOSX_DEPLOYMENT_TARGET=15.0
app=VozLocal.app
bin=$app/Contents/MacOS
res=$app/Contents/Resources
mkdir -p "$bin" "$res" VozLocal.iconset
cp Info.plist "$app/Contents/"
cp -R Chrome deps/*.bin *LICENSE* README.txt "$res/"
for n in 16 32 128 256 512; do
 sips -z $n $n Logo.png --out "VozLocal.iconset/icon_${n}x$n.png" >/dev/null
 sips -z $((n*2)) $((n*2)) Logo.png --out "VozLocal.iconset/icon_${n}x$n@2x.png" >/dev/null
done
iconutil -c icns VozLocal.iconset -o "$res/VozLocal.icns"
for arch in arm64 x86_64; do
 swiftc -swift-version 5 -O -target "$arch-apple-macos15.0" -o Bridge-$arch Bridge.swift
 swiftc -swift-version 5 -O -target "$arch-apple-macos15.0" -o VozLocal-$arch main.swift Capture.swift State.swift Views.swift Engine.swift
done
for tool in Bridge VozLocal; do
 lipo -create $tool-arm64 $tool-x86_64 -output "$bin/$tool"
done
cp deps/whisper-cli "$bin/"
for tool in Bridge whisper-cli; do
 codesign --force --sign - "$bin/$tool"
done
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
python3 test_bridge.py "$bin/Bridge"
mkdir -p demo
cp deps/demo.wav demo/0.wav
cp deps/demo.wav demo/1.wav
"$bin/VozLocal" --smoke "$PWD/demo"
mkdir -p package
cp -R "$app" README.txt package/
ln -s /Applications package/Applications
hdiutil create -volname VozLocal -srcfolder package -ov -format UDZO VozLocal-8.3-macOS.dmg
hdiutil verify VozLocal-8.3-macOS.dmg
shasum -a 256 VozLocal-8.3-macOS.dmg > VozLocal-8.3-macOS.sha256


