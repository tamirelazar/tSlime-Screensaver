// Single-choice Settings model adapted from Aerial 2fcb2b8.

import AppKit
import Foundation

private let wallpaperChoiceID = "oozel-live"
private let wallpaperDisplayName = "AppexSaverMinimal"

/// The tile's right-click item. `invokeContextMenuAction` receives this ID.
let tuneMenuItemID = "tune"
/// Opens the host app's Tune surface; see `SaverTuningSurface.urlScheme`.
let tuneURL = URL(string: "appexsaverminimal://settings")!

func buildSettingsViewModelsXPC() async -> AnyObject? {
    let bundleID = Bundle.main.bundleIdentifier ?? "net.aerialscreensaver.AppexSaverMinimal.WallpaperExtension"

    guard let thumbnailURL = wallpaperThumbnailURL() else {
        debugLog("  [Settings] Failed to generate thumbnail")
        return makeEmptyGroupsResponse()
    }

    return remapToRealXPC(makeSettingsViewModels(bundleID: bundleID, thumbnailURL: thumbnailURL))
}

func makeSettingsViewModels(bundleID: String, thumbnailURL: URL) -> SettingsViewModels {
    let groupID = GroupID(id: "oozel-screen-saver")

    let choiceID = ChoiceID(
        descriptor: ChoiceIDDescriptor(
            provider: ChoiceProviderID(rawValue: bundleID),
            files: [],
            configuration: Data(wallpaperChoiceID.utf8),
        ),
    )

    let choiceDescriptor = ChoiceDescriptor(
        id: choiceID,
        localizedDescription: "",
        thumbnail: .image(url: thumbnailURL),
        isDownloaded: true,
        // WallpaperTypes only offers a legacy configuration-sheet button.
        // System Settings looks up a screen saver module named after the
        // item ID, and any module it can find also gets its own tile.
        options: [],
    )

    let item = SettingsItem(
        id: SettingsItemID(id: wallpaperChoiceID),
        localizedName: wallpaperDisplayName,
        thumbnail: .image(url: thumbnailURL),
        choice: choiceDescriptor,
        contentBadge: .none,
        showInTopLevel: true,
        sortOrder: 0,
        disposability: .none,
        contextMenu: ContextMenu(items: [
            ContextMenuItem(
                id: ContextMenuItemID(id: tuneMenuItemID),
                localizedTitle: "Tune\u{2026}",
                isDestructive: false,
            ),
        ]),
    )

    let group = SettingsGroup(
        id: groupID,
        items: [item],
        localizedName: wallpaperDisplayName,
        disposability: .none,
        sortOrder: -50,
        sortID: GroupSortID(id: "net.aerialscreensaver.AppexSaverMinimal.WallpaperExtension"),
        allChoiceID: nil,
        shouldHideItemLabels: false,
        contextMenu: nil,
        thumbnail: nil,
    )

    let viewModel = SettingsViewModel(
        groups: [group],
        refreshPolicy: .default,
        isModificationDisabled: false,
    )

    // The Screen Saver picker discovers the non-nil screenSaver model.
    return SettingsViewModels(
        desktop: viewModel,
        screenSaver: viewModel,
    )
}

/// Fallback: empty groups view model.
func makeEmptyGroupsResponse() -> AnyObject? {
    let emptyViewModel = SettingsViewModel(
        groups: [],
        refreshPolicy: .default,
        isModificationDisabled: false,
    )
    let empty = SettingsViewModels(
        desktop: emptyViewModel,
        screenSaver: emptyViewModel,
    )
    return remapToRealXPC(empty)
}

/// Archive via ShimViewModelsXPC, remap class name on unarchive to WallpaperSettingsViewModelsXPC.
func remapToRealXPC(_ viewModels: SettingsViewModels) -> AnyObject? {
    let shim = ShimViewModelsXPC(value: viewModels)

    let data: Data
    do {
        data = try NSKeyedArchiver.archivedData(withRootObject: shim, requiringSecureCoding: false)
    } catch {
        debugLog("  [Remap] Archive failed: \(error)")
        return nil
    }

    guard let realClass = objc_getClass("WallpaperSettingsViewModelsXPC") as? AnyClass else {
        debugLog("  [Remap] WallpaperSettingsViewModelsXPC class not found")
        return nil
    }

    guard let unarchiver = try? NSKeyedUnarchiver(forReadingFrom: data) else {
        debugLog("  [Remap] Failed to create unarchiver")
        return nil
    }
    unarchiver.requiresSecureCoding = false
    unarchiver.decodingFailurePolicy = .setErrorAndReturn
    unarchiver.setClass(realClass, forClassName: "ShimViewModelsXPC")

    let result = unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey)
    if let error = unarchiver.error {
        debugLog("  [Remap] Unarchive error: \(error)")
    }
    unarchiver.finishDecoding()

    return result as AnyObject?
}

/// Stage the bundled static thumbnail into the Caches directory.
/// (System Settings reads this URL; staging to our Caches dir matches the location the
/// previous generated thumbnail used and is known to be readable by WallpaperAgent.)
private func wallpaperThumbnailURL() -> URL? {
    let fm = FileManager.default
    guard let src = Bundle.main.url(forResource: "thumbnail", withExtension: "png") else {
        debugLog("  [Settings] Bundled thumbnail not found")
        return nil
    }
    guard let cacheDir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first else {
        return src
    }
    try? fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    let dst = cacheDir.appendingPathComponent("oozel-wallpaper-thumbnail.png")
    do {
        try Data(contentsOf: src).write(to: dst, options: .atomic)
        return dst
    } catch {
        debugLog("  [Settings] Failed to stage thumbnail: \(error)")
        return src
    }
}
