// swift-tools-version:5.9
// 게임 엔진만 묶은 패키지 — Mac 없이(리눅스/CI) `swift test`로 규칙을 검증한다.
// 앱 타깃은 CountNemo.xcodeproj가 같은 소스를 직접 컴파일한다.
import PackageDescription

let package = Package(
    name: "CountNemoCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "CountNemoCore", targets: ["CountNemoCore"]),
    ],
    targets: [
        .target(
            name: "CountNemoCore",
            path: "CountNemo",
            exclude: ["App", "Views", "Online", "Ads", "Store", "Assets.xcassets", "Info.plist", "PrivacyInfo.xcprivacy",
                      "InfoPlist.xcstrings", "Localizable.xcstrings"],
            sources: ["Engine"]
        ),
        .testTarget(
            name: "CountNemoCoreTests",
            dependencies: ["CountNemoCore"],
            path: "Tests/CountNemoCoreTests"
        ),
    ]
)
