# Native Screen Saver settings → Tune route (ticket #52)

## Findings on macOS 26.5.1 (25F80)

The native `com.apple.wallpaper` provider supplies its selected-saver controls
through `SettingsProvider.swift`'s `ChoiceDescriptor.options`. The macOS 26.5.1
`WallpaperTypes.framework` SDK stub exports five `WallpaperOptionEnum` cases:
`color`, `group`, `button`, `picker`, and `toggle`. Its `OptionButton.Action`
exports only `customizeLegacyScreenSaver`. There is no exported button action
for opening a URL, launching an app, or invoking the provider. The provider's
XPC protocol has a context-menu callback, but no option-button callback.

The installed-build experiments recorded in [ticket #52](https://github.com/tamirelazar/tSlime-Screensaver/issues/52)
confirm the practical limit: a `button` with `customizeLegacyScreenSaver`
appeared as **Options…**, but its click opened neither the app nor a sheet.
The test used a visibly changed description to confirm that System Settings
had refreshed its provider model before clicking the button. Adding a
`ScreenSaverConfigurationSheetViewControllerClass` to the native extension and
implementing a configuration controller did not change the result: clicking
**Options…** did not load the controller.
Adding a Tune context-menu item to the group or item showed no visible menu in
the Screen Saver picker, even when the item was removable. Embedding the
legacy `com.apple.screensaver` extension beside the native provider did not
make that button work and could register a second tile.

These observations were first read as an OS limit. The host investigation below
shows that the context menu never decoded, which was our bug. The button looks
up a screen saver module named after our tile's item ID. Any module it can find
also appears as its own legacy tile, so that part is an OS limit after all.
The host app's `appexsaverminimal://settings` handler and Tune surface already
work through the legacy sheet. The native provider now reaches them through a
**Tune…** context-menu item (see Outcome).

## Native Options blocker

The requested result is a working **Options…** button in System Settings while
retaining the native provider and its frameless live preview. A description
directing users to the host app does not meet it, and replacing the native
provider with the legacy provider is outside the requested solution.
The installed native provider now supplies an empty description. A refreshed
System Settings picker shows no tuning instruction beneath the selected preview.

The macOS 26.5.1 `WallpaperExtensionKit` settings-provider interface exposes
view-model delivery and a context-menu action callback, but no button-action
callback. `WallpaperTypes.OptionButton.Action` exposes only
`customizeLegacyScreenSaver`. The System Settings host's Options path calls
`presentConfigureSheetWithCompletionBlock:` on `LegacyScreenSaverModule`, or
`requestConfigurationSheetViewController:` on a `ScreenSaverModule`. The native
provider is neither module type, so adding a controller class to its bundle
does not put it on that path. The installed-build click test confirmed that.
The next section explains how the host picks that module.

## Host investigation (2026-09-24, macOS 26.5.1)

These findings come from reading the System Settings `Wallpaper.appex` and
`WallpaperLegacyExtension.appex` binaries, and from decoding test payloads
against the live `WallpaperTypes` and `ScreenSaver` frameworks in a
standalone process. No installed-build click test has confirmed them yet.

### The context-menu shim does not decode

`CodableShims.swift` inherited `ContextMenuItem` from Aerial as
`{identifier, name}`. The real `WallpaperTypes.ContextMenuItem` is
`{id: {id}, localizedTitle, isDestructive}`. Decoding our shape with the live
type fails with `keyNotFound 'id'`; the real shape decodes. Our `SettingsItem`
shim also has no `contextMenu` field. The earlier context-menu experiments
therefore never delivered a menu to System Settings, so they say nothing
about whether the picker shows one.

[Phosphene](https://github.com/kageroumado/phosphene) ships the correct shape
on its items and group. Its `invokeContextMenuAction` handler maps the menu
item identifier to a `phosphene://` URL and opens it with
`NSWorkspace.shared.open` from the sandboxed extension. It uses this in the
Wallpaper picker; the Screen Saver picker is untested. Phosphene also notes
that System Settings caches the settings model on disk and, on macOS 26.6,
re-queries it only after a reinstall or OS update, so every retest needs a
confirmed refresh.

### How Options… finds a sheet

`OptionButton.Action.customizeLegacyScreenSaver` carries no data: the live
type has size 0 and re-encodes any payload as `{}`. The button therefore
cannot name its target.

System Settings renders the button with `LegacyScreenSaverOptionsView`, whose
fields are `moduleName`, `localizedLabel`, `localizedTitle`, `enabled`, and
the loaded-module state. `Wallpaper.appex` builds it from the tile's
`WallpaperSettingsItem.ID.description`, which is the item's `id` string, plus
the button's label, title, and enabled state. Its task runs:

1. `ScreenSaverModules.sharedInstance`
2. `findModulesWithOrder:forceRebuild:`
3. `findModuleWithName:` with `moduleName`, logging
   `Could not find selected screen saver module: %s` on a miss
4. `hasConfigureSheet`, then `presentConfigureSheetWithCompletionBlock:` or
   `requestConfigurationSheetViewController:`

`Wallpaper.appex` never imports `ScreenSaverWallpaperChoiceConfiguration` or
the choice's configuration getter, so the choice configuration plays no part.
Our item ID is `oozel-live`, no module has that name, and the click does
nothing. This explains all three button tests, including the configuration
controller whose `loadView` never ran: the lookup fails before any module is
asked for a sheet.

### Second-tile constraint

`findModuleWithName:` only searches modules that `ScreenSaverModules`
registers: bundles in the Screen Savers directories and `com.apple.screensaver`
extensions. On this Mac it lists `FloatingMessage`, `Random`,
`Magic Window Air`, and `Electric Sheep`.

`WallpaperLegacyExtension` builds its tiles from the same registry. It asks
`sortedModulesForType:` for both `Apple` and `Other`, which together cover
every module outside `/System/Library/Screen Savers`. It drops a module only
when its name, path, display name, or thumbnail is missing:

- `ScreenSaverModule` sets the name and path from the bundle path.
- `displayName` falls back to the bundle file name.
- The thumbnail falls back from the bundle's `thumbnail` resource, to an image
  named after the module, to the extension's own `Default` asset, which ships
  in its asset catalog.

Every module that Options… can find therefore gets its own tile. The
Options… route cannot meet the single-tile criterion on macOS 26.5.1.

## Outcome

1. **Live-decoder canary: done.** `scripts/test-wallpaper-settings-shims.sh`
   builds the extension's shims and settings provider with
   `tests/WallpaperSettingsShimTests.swift`. It remaps the model into
   `WallpaperSettingsViewModelsXPC`, then archives that object and decodes it
   back into the shims. The round trip must return the model unchanged.
   Apple's decoders ignore unknown keys, so the return leg is what catches a
   misnamed optional field. With Aerial's `{identifier, name}` menu item, the
   canary fails at the remap. It also showed that Apple's types dropped the
   inherited choice `id`, `identifier`, `provider`, and `name` fields and the
   item ID's descriptor. The shims now match the live shapes exactly: item ID
   `{id}`, choice `{id: {descriptor: {provider, files, configuration}},
   localizedDescription, thumbnail, isDownloaded, options}`, and menu item
   `{id: {id}, localizedTitle, isDestructive}`.
2. **Options… spike: stopped at its gate.** The static analysis above shows
   that no module can be found without also being tiled. No throwaway module
   was installed. Only a click test would confirm the `moduleName` source at
   runtime. It would need a module that has a configure sheet and the same
   name as our item ID, which means a second tile for the test's duration.
3. **Context-menu fallback: working.** The tile carries a **Tune…** menu item
   (`tuneMenuItemID = "tune"`). System Settings reads the item's menu, not
   the group's. `invokeContextMenuAction` receives the ID as an `NSString` and
   opens `appexsaverminimal://settings` with `NSWorkspace`, the same route
   Phosphene uses. The host app maps that scheme to `SaverTuningSurface.show()`.
   Verified on the installed build (260924.2228), 2026-09-24: the menu
   appears on the tile in both the Wallpaper pane and the Screen Saver sheet.
   Choosing it logged `invokeContextMenuAction` in WallpaperAgent, then
   `CONTEXT MENU item=tune group=oozel-live` and `open … = true` in the
   extension, and the host app launched.

Costs: the context menu is only reachable by right-click, which arguably
misses the visible-control criterion. A picker or toggle that opens Tune when
changed is ruled out: it stays changed after the app opens.

### Stale extension copies invalidated earlier click tests

The first click test showed no menu. WallpaperAgent was launching build
260924.0252 from `/private/tmp/tslime-install-derived`, not the installed
app. `pluginkit` had three copies registered under the same bundle ID: that
one, the DerivedData build, and `/Applications`. The agent's view-model cache
(`$(getconf DARWIN_USER_CACHE_DIR)/com.apple.wallpaper.agent/com.apple.wallpaper.view-model-cache/extension-<bundle id>-{desktop,screenSaver}`)
kept storing that copy's model, which still had the old description text.
Unregistering the other copies (`pluginkit -r <path>`), clearing those two
cache files, and reopening System Settings made the agent launch the
installed build.

Earlier click tests may have run whichever copy the system chose, so their
results are unreliable. The static analysis of the Options… route does not
depend on them.

## Regression check for a future native route

Before testing, confirm that exactly one copy of the extension is registered
(`pluginkit -m -A -D -v -i net.aerialscreensaver.AppexSaverMinimal.WallpaperExtension`).
Also confirm that the running extension process is the installed one
(`ps -axo command | grep OozelWallpaperExtension`). Then check the agent's cached
model for the change under test. On an installed app, verify all of the
following in System Settings → Wallpaper → Screen Saver:

1. Exactly one AppexSaverMinimal tile appears, with the static thumbnail.
2. Selecting it shows the frameless animated large preview and a visible,
   keyboard-accessible control for Tune.
3. Activating that control opens the host app directly on its Tune surface.
4. Starting the full-screen saver still uses the saved settings.

An SDK symbol check alone cannot replace step 3: the legacy action is an
example of a visible control whose click did not work for the native provider.
The live-decoder canary (`scripts/test-wallpaper-settings-shims.sh`) catches
shim shape errors, but it does not replace the click test either.
