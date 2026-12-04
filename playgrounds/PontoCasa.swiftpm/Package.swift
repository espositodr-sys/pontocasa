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
            displayVersion: "0.2",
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
