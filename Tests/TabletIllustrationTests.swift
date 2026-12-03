import AppKit

// After ./build.sh, run: swiftc Sources/Models.swift Tests/TabletIllustrationTests.swift -o /tmp/test-art && /tmp/test-art
@main
enum TabletIllustrationTests {
    static func main() throws {
        let appPath = CommandLine.arguments.dropFirst().first ?? "build/Graphire Tablet.app"
        let bundle = Bundle(url: URL(fileURLWithPath: appPath))!
        let names = TabletModel.all.map(\.illustrationName) + ["disconnected"]
        var artwork = Set<Data>()

        for name in names {
            guard let url = bundle.url(forResource: name, withExtension: "png", subdirectory: "DeviceArt"),
                  let image = NSImage(contentsOf: url), image.isValid else {
                fatalError("Missing or unreadable bundled tablet illustration: \(name)")
            }
            let data = try Data(contentsOf: url)
            precondition(artwork.insert(data).inserted, "Duplicate tablet illustration: \(name)")
        }
        print("Verified all \(names.count) bundled tablet illustrations")
    }
}
