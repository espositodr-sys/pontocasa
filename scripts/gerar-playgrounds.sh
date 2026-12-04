#!/bin/bash
# Gera playgrounds/PontoCasa.swiftpm, a versão do PontoCasa que abre no app
# Swift Playgrounds do iPad (sem Mac e sem Xcode).
#
# O Playgrounds aceita um único módulo, então os arquivos do núcleo
# (PontoCasaCore) e do app são copiados juntos e as linhas
# "import PontoCasaCore" são removidas. O código-fonte continua sendo o das
# pastas PontoCasa/ e PontoCasaCore/: rode este script depois de mudá-las.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=playgrounds/PontoCasa.swiftpm
VERSION=$(grep -m1 "MARKETING_VERSION" PontoCasa.xcodeproj/project.pbxproj | sed 's/.*= *\(.*\);/\1/')

rm -rf "$OUT"
mkdir -p "$OUT/Nucleo" "$OUT/App"
cp -R PontoCasa/Assets.xcassets "$OUT/Assets.xcassets"

copy() {
  local src=$1 dest=$2
  for f in "$src"/*.swift; do
    sed '/^import PontoCasaCore$/d; /^@testable import PontoCasaCore$/d' "$f" > "$dest/$(basename "$f")"
  done
}
copy PontoCasaCore/Sources/PontoCasaCore "$OUT/Nucleo"
for dir in App Models Services Views; do
  mkdir -p "$OUT/App/$dir"
  copy "PontoCasa/$dir" "$OUT/App/$dir"
done

cat > "$OUT/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>UIFileSharingEnabled</key>
	<true/>
	<key>LSSupportsOpeningDocumentsInPlace</key>
	<true/>
	<key>CFBundleDevelopmentRegion</key>
	<string>pt-BR</string>
</dict>
</plist>
PLIST

cat > "$OUT/Package.swift" <<SWIFT
// swift-tools-version: 5.9

// PontoCasa para o app Swift Playgrounds (iPad).
// ARQUIVO GERADO por scripts/gerar-playgrounds.sh: não edite aqui.

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "PontoCasa",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "PontoCasa",
            targets: ["AppModule"],
            bundleIdentifier: "io.github.espositodr-sys.pontocasa",
            displayVersion: "$VERSION",
            bundleVersion: "1",
            appIcon: .asset("AppIcon"),
            accentColor: .asset("AccentColor"),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ],
            capabilities: [
                .faceID(purposeString: "O Face ID protege a área administrativa do PontoCasa.")
            ],
            appCategory: .business,
            additionalInfoPlistContentFilePath: "Info.plist"
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: ".",
            exclude: ["Info.plist"]
        )
    ]
)
SWIFT

echo "Gerado: $OUT"
