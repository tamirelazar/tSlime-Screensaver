# AppexSaverMinimal live Screen Saver preview

This target supplies the user-facing `AppexSaverMinimal` screen saver through a
`com.apple.wallpaper` extension. The static picker tile is `thumbnail.png`;
the large selected image is a live `tslime` session. On macOS 26, WallpaperAgent
requests a remote Core Animation context through its private XPC protocol.
The extension attaches a `CAMetalLayer` to that context. A small opt-in
SwiftTerm bridge copies the renderer's Metal drawable into the remote layer on
the same command buffer. There is no CPU pixel readback.

The selected image uses an 80 × 32 terminal, a frameless 16:10 scene with five
cells of padding, 10 fps, the current theme variant's outer background, and a
foreground palette with saturation ×1.12 and contrast ×1.08 around 0.23. The
normal screen saver request uses `TerminalManager`, including the stored font,
theme, frame, geometry and frame rate. `SaverSettingsStore` observes theme
changes during the selected preview. Each XPC acquisition owns a context,
terminal, child process and timer; invalidation stops them.

## Dependencies and limits

- Requires macOS 26 or later. Apple's `com.apple.wallpaper` extension point,
  `Wallpaper*XPC` classes, and `CAContext.remoteContext` used here are private
  interfaces. A macOS update may change their names or behavior. The old
  `ScreenSaver.framework` target remains in the project but is not bundled in
  the app while this native extension is the selected implementation.
- `CodableShims.swift`, `RuntimeHelpers.swift`, and the settings model are
  adapted from Aerial at commit `2fcb2b8`; see `AERIAL-LICENSE`. The shims
  have since been re-matched to the live macOS 26.5.1 types. Run
  `scripts/test-wallpaper-settings-shims.sh` after each macOS update; it
  decodes the model through Apple's private types and back.
- The tile's **Tune…** context-menu item opens `appexsaverminimal://settings`,
  which shows the host app's Tune surface.
- The SwiftTerm fork must include the bridge change from
  `SwiftTerm-wallpaper-bridge.patch`, based on pinned fork revision
  `6724422fd46908760eabd242dec7c576ade53f2a`.
  The patch adds `TerminalView.remoteMetalLayer` and a GPU blit/present after
  each rendered frame. It is opt-in and leaves ordinary terminal rendering
  unchanged.
- The extension requests sandbox exceptions for the Core Animation render
  server, CoreDisplay, ViewBridge and read-only access to the host's settings
  domain. These are implementation requirements of the private provider and
  should be rechecked on each supported macOS release.

## Verification on macOS 26

The implementation was exercised on macOS 26.5.1 (25F80). WallpaperAgent
requested 1920 × 1080 at 2× display scale; the selected image was live at
80 × 32 cells and 10 fps. The full-screen request used a 190 × 56 terminal at
the saved 30 fps. These proportions depend on the system font metrics and
display size, so the 64 × 20 scene extent is approximate on other displays.

Build the `AppexSaverMinimal` scheme, install the app, and press Install in its
window. In System Settings → Wallpaper → Screen Saver, select
**AppexSaverMinimal**. The tile should be static and the large image should
animate. The extension logs `METAL bridge started grid=80x32` and then roughly
10 presented frames per second. Starting the screen saver produces a nonpreview
`ACQUIRE` and `TerminalManager` logs its stored settings and frame rate. Exit the
saver and confirm `INVALIDATE` plus `diag stop()`.
