// swift-tools-version: 5.9

// Projeto de teste para o app Swift Playgrounds (iPad).
// Confere se os recursos que o PontoCasa usa funcionam dentro do Playgrounds.

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Teste PontoCasa",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "Teste PontoCasa",
            targets: ["AppModule"],
            bundleIdentifier: "io.github.espositodr-sys.pontocasa.teste",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .clock),
            accentColor: .presetColor(.teal),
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
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
