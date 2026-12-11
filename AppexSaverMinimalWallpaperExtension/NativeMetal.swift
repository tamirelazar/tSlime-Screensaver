// Render SwiftTerm into a WallpaperAgent-owned Metal surface.
import AppKit
import Darwin
import Metal
import QuartzCore
import SwiftTerm

final class NativeMetal {
    let preview: Bool
    private let settings = SaverSettingsStore()
    let window: NSWindow
    let root: NSView
    let terminal: LocalProcessTerminalView
    let remoteRoot: CALayer
    let remoteMetal: CAMetalLayer
    let fullScreenManager: TerminalManager?
    private var timer: Timer?
    private var lastCount: UInt64 = 0
    private var theme: ThemeAppearance { settings.effective.appearance }

    var layer: CALayer { remoteRoot }

    init(size: CGSize, scale: CGFloat, preview: Bool) {
        self.preview = preview
        let renderSize = preview ? CGSize(width: 824, height: 608) : size
        let renderScale: CGFloat = preview ? 1 : scale
        let frame = NSRect(origin: .zero, size: renderSize)
        window = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: renderSize.width, height: renderSize.height),
                          styleMask: [.borderless], backing: .buffered, defer: false)
        window.ignoresMouseEvents = true
        window.isOpaque = false
        window.alphaValue = 0
        root = NSView(frame: frame)
        root.wantsLayer = true
        root.layer?.contentsScale = scale
        window.contentView = root
        terminal = LocalProcessTerminalView(frame: frame)
        terminal.autoresizingMask = [.width, .height]
        terminal.font = NSFont.monospacedSystemFont(ofSize: 16, weight: .regular)
        terminal.metalBufferingMode = .perFrameAggregated
        terminal.metalScaleFactorOverride = renderScale
        terminal.nativeBackgroundColor = Self.color(hex: settings.effective.appearance.variant.outer)
        if preview { root.addSubview(terminal) }

        remoteRoot = CALayer()
        remoteRoot.frame = NSRect(origin: .zero, size: size)
        remoteRoot.backgroundColor = Self.color(hex: settings.effective.appearance.variant.outer).cgColor
        remoteMetal = CAMetalLayer()
        remoteMetal.frame = remoteRoot.bounds
        remoteMetal.contentsScale = scale
        remoteMetal.drawableSize = CGSize(width: renderSize.width * renderScale,
                                          height: renderSize.height * renderScale)
        remoteMetal.pixelFormat = .bgra8Unorm
        remoteMetal.framebufferOnly = false
        remoteMetal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        let device = MTLCreateSystemDefaultDevice()
        remoteMetal.device = device
        terminal.remoteMetalLayer = remoteMetal
        fullScreenManager = preview ? nil : TerminalManager(remoteMetalLayer: remoteMetal,
                                                            remoteMetalScale: scale)
        remoteRoot.addSublayer(remoteMetal)
    }

    func start() {
        window.orderFront(nil)
        if let fullScreenManager {
            fullScreenManager.attach(to: root)
            fullScreenManager.start()
            debugLog("METAL bridge full-screen manager started destination=\(root.frame)")
            return
        }
        do {
            try terminal.setUseMetal(true)
        } catch {
            debugLog("METAL bridge enable failed: \(error)")
            return
        }
        settings.onProcessChange = { [weak self] _ in self?.restartPreview() }
        settings.startObserving()
        launchPreview()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            let status = self.terminal.metalRendererStatus
            let delta = status.presentedFrameCount &- self.lastCount
            self.lastCount = status.presentedFrameCount
            debugLog("METAL bridge frames=\(delta) total=\(status.presentedFrameCount) state=\(status.state)")
        }
    }

    private func restartPreview() {
        terminal.terminate()
        remoteRoot.backgroundColor = Self.color(hex: theme.variant.outer).cgColor
        terminal.nativeBackgroundColor = Self.color(hex: theme.variant.outer)
        launchPreview()
    }

    private func launchPreview() {
        guard let binary = Bundle.main.url(forResource: "tslime", withExtension: nil) else {
            debugLog("METAL bridge missing tslime")
            return
        }
        var arguments = theme.arguments
        if let frameIndex = arguments.firstIndex(of: "--window-frame") {
            arguments[frameIndex + 1] = "none"
        }
        if let paletteIndex = arguments.firstIndex(of: "--palette") {
            arguments[paletteIndex + 1] = Self.boostedPalette(theme.variant.palette)
        }
        arguments += ["--aspect", "16:10", "--window-padding", "5", "--fps", "10"]
        terminal.startProcess(executable: binary.path, args: arguments)
        if let process = terminal.process, process.running {
            let fd = process.childfd
            var size = winsize(ws_row: UInt16(clamping: terminal.getTerminal().rows),
                               ws_col: UInt16(clamping: terminal.getTerminal().cols),
                               ws_xpixel: UInt16(clamping: Int(terminal.frame.width)),
                               ws_ypixel: UInt16(clamping: Int(terminal.frame.height)))
            _ = PseudoTerminalHelpers.setWinSize(masterPtyDescriptor: fd, windowSize: &size)
            var tty = termios()
            if tcgetattr(fd, &tty) == 0 {
                tty.c_oflag &= ~tcflag_t(ONLCR)
                _ = tcsetattr(fd, TCSANOW, &tty)
            }
        }
        debugLog("METAL bridge started grid=\(terminal.getTerminal().cols)x\(terminal.getTerminal().rows) preview=\(preview) theme=\(theme.theme.rawValue) variant=\(theme.variantID) visible=\(window.isVisible) occlusion=\(window.occlusionState.rawValue)")
    }

    func update(size: CGSize, scale: CGFloat) {
        let renderSize = preview ? CGSize(width: 824, height: 608) : size
        let renderScale: CGFloat = preview ? 1 : scale
        root.frame = NSRect(origin: .zero, size: renderSize)
        root.layer?.contentsScale = renderScale
        window.setContentSize(renderSize)
        terminal.frame = root.bounds
        terminal.metalScaleFactorOverride = renderScale
        fullScreenManager?.updateFrame(root.bounds)
        remoteRoot.frame = NSRect(origin: .zero, size: size)
        remoteMetal.frame = remoteRoot.bounds
        remoteMetal.contentsScale = scale
        remoteMetal.drawableSize = CGSize(width: renderSize.width * renderScale,
                                          height: renderSize.height * renderScale)
    }

    private static func color(hex: String) -> NSColor {
        let rgb = UInt32(hex, radix: 16) ?? 0
        return NSColor(srgbRed: CGFloat((rgb >> 16) & 0xff) / 255,
                       green: CGFloat((rgb >> 8) & 0xff) / 255,
                       blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
    }

    private static func boostedPalette(_ palette: String) -> String {
        palette.split(separator: ",").map { entry in
            let color = color(hex: String(entry.dropFirst()))
            let saturated = color.usingColorSpace(.deviceRGB) ?? color
            let red = Double(saturated.redComponent)
            let green = Double(saturated.greenComponent)
            let blue = Double(saturated.blueComponent)
            let luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue
            let values = [red, green, blue].map { channel in
                let vivid = luminance + (channel - luminance) * 1.12
                return Int((max(0, min(1, 0.23 + (vivid - 0.23) * 1.08)) * 255).rounded())
            }
            return String(format: "#%02x%02x%02x", values[0], values[1], values[2])
        }.joined(separator: ",")
    }


    func stop() {
        timer?.invalidate()
        timer = nil
        settings.stopObserving()
        settings.onProcessChange = nil
        if let fullScreenManager { fullScreenManager.stop() }
        else { terminal.terminate() }
        window.close()
    }
}
