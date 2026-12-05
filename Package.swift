// swift-tools-version: 6.0
// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import PackageDescription

let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "FileroomCustodianCore",
    defaultLocalization: "en",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "FileroomCustodianCore", targets: ["FileroomCustodianCore"]),
        .executable(name: "CustodianExample", targets: ["CustodianExample"]),
    ],
    targets: [
        .target(
            name: "FileroomCustodianCore",
            swiftSettings: v5
        ),
        .executableTarget(
            name: "CustodianExample",
            dependencies: ["FileroomCustodianCore"],
            swiftSettings: v5
        ),
        .testTarget(
            name: "FileroomCustodianCoreTests",
            dependencies: ["FileroomCustodianCore"],
            swiftSettings: v5
        ),
    ]
)
