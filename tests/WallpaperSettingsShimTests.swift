// Compiled with the extension's shims by test-wallpaper-settings-shims.sh.
// Replays the Settings model remap against the live private frameworks.
import Foundation

func debugLog(_ message: String) { print(message) }

@main
struct WallpaperSettingsShimTests {
    static func main() {
        func require(_ condition: @autoclosure () -> Bool, _ message: String) {
            guard condition() else { fatalError(message) }
        }

        let kit = "/System/Library/PrivateFrameworks/WallpaperExtensionKit.framework/WallpaperExtensionKit"
        require(dlopen(kit, RTLD_NOW) != nil, "WallpaperExtensionKit must load")

        let thumbnail = URL(fileURLWithPath: "/tmp/oozel-wallpaper-thumbnail.png")
        let model = makeSettingsViewModels(bundleID: "net.aerialscreensaver.ShimTests", thumbnailURL: thumbnail)

        // Apple's decoder rejects a shape mismatch here; the remap returns nil.
        guard let real = remapToRealXPC(model) else {
            fatalError("WallpaperSettingsViewModelsXPC rejected the model; see the [Remap] error above")
        }
        require(String(describing: type(of: real)) == "WallpaperSettingsViewModelsXPC",
                "The remap must produce Apple's XPC class")

        // Apple's decoder ignores unknown keys. Reading the real object back
        // catches a field it silently dropped, such as a misnamed context menu.
        let archived: Data
        do {
            archived = try NSKeyedArchiver.archivedData(withRootObject: real, requiringSecureCoding: false)
        } catch {
            fatalError("Archiving the real model failed: \(error)")
        }
        guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: archived) else {
            fatalError("The real model's archive must open")
        }
        unarchiver.requiresSecureCoding = false
        unarchiver.setClass(ShimViewModelsXPC.self, forClassName: "WallpaperSettingsViewModelsXPC")
        let roundTrip = unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? ShimViewModelsXPC
        unarchiver.finishDecoding()
        guard let roundTrip else { fatalError("The real model must decode back into the shims") }
        if roundTrip.value != model {
            print("sent:     \(model)")
            print("returned: \(roundTrip.value)")
            fatalError("Apple's types dropped or changed a field of the Settings model")
        }

        let item = model.screenSaver?.groups.first?.items.first
        require(item?.contextMenu?.items.map(\.id.id) == [tuneMenuItemID],
                "The Screen Saver tile must offer the Tune menu item")
        require(tuneURL.scheme == "appexsaverminimal", "Tune must open the host app's URL scheme")

        print("Wallpaper settings shims match the live WallpaperTypes encoding")
    }
}
