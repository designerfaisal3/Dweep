// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Dweep",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Dweep",
            path: "Sources/Dweep",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("EventKit"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
