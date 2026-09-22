import AppKit
import CoreText
import Darwin
import SwiftTerm

@main
enum ThumbnailGridTests {
    static func main() {
        setbuf(stdout, nil)
        _ = NSApplication.shared
        let fontDirectory = URL(fileURLWithPath: CommandLine.arguments[1])
        for name in ["JuliaMono-Bold.ttf", "JetBrainsMonoNerdFontMono-Regular.ttf"] {
            precondition(CTFontManagerRegisterFontsForURL(fontDirectory.appendingPathComponent(name) as CFURL,
                                                       .process, nil))
        }
        let domain = "thumbnail-grid-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        let settings = SaverSettingsStore(defaults: defaults)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                              styleMask: .borderless, backing: .buffered, defer: false)
        let host = NSView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        window.contentView = host
        precondition(!window.isVisible, "The checks must not take the screen")
        let manager = TerminalManager(settings: settings, frameRateOverride: .thirty,
                                      gridOverride: (columns: 64, rows: 20))
        manager.attach(to: host)
        let container = host.subviews.first!
        let terminal = container.subviews.compactMap { $0 as? LocalProcessTerminalView }.first!
        terminal.startProcess(executable: "/bin/cat", args: [])
        let pid = terminal.process!.shellPid
        defer { manager.stop() }

        func check(_ label: String) {
            host.layoutSubtreeIfNeeded()
            manager.updateFrame(host.bounds)
            let model = terminal.getTerminal()
            precondition(model.cols == 64 && model.rows == 20, "\(label): grid drifted to \(model.cols)x\(model.rows)")
            precondition(terminal.frame == terminal.getOptimalFrameSize(), "\(label): font geometry mismatch")
            // AppKit's inverse coordinate transform can add floating-point
            // roundoff (e.g. 657.0000000000001), so compare geometry to 0.01 pt.
            precondition(abs(container.bounds.width - terminal.frame.width) < 0.01)
            precondition(abs(container.bounds.height - terminal.frame.height) < 0.01)
            precondition(container.frame == host.bounds)
            let physicalFrame = terminal.convert(terminal.bounds, to: host)
            precondition(abs(physicalFrame.width - host.bounds.width) < 0.01)
            precondition(abs(physicalFrame.height - host.bounds.height) < 0.01)
            var size = winsize()
            precondition(ioctl(terminal.process!.childfd, TIOCGWINSZ, &size) == 0)
            precondition(size.ws_col == 64 && size.ws_row == 20, "\(label): PTY did not follow grid")
            precondition(terminal.process!.shellPid == pid, "\(label): child restarted")
            precondition(!window.isVisible)
            print("PASS \(label): grid/PTY 64x20, transformed view fills host, child survives")
        }

        check("initial attachment")
        for source in BrailleSource.allCases {
            var staged = settings.effective
            staged.braille = BrailleSettings(source: source, dotSizeFraction: 0.7, cornerFraction: 1)
            settings.stage(staged)
            for size in [CGSize(width: 1920, height: 1080), CGSize(width: 800, height: 600),
                         CGSize(width: 190, height: 100), CGSize(width: 2560, height: 1440)] {
                host.setFrameSize(size)
                check("\(source.rawValue) at \(Int(size.width))x\(Int(size.height))")
            }
        }
        manager.stop()
        precondition(host.subviews.isEmpty, "Stopping must remove the scaled container")
        manager.attach(to: host)
        let restarted = host.subviews.first!.subviews.compactMap { $0 as? LocalProcessTerminalView }.first!
        precondition(restarted.getTerminal().cols == 64 && restarted.getTerminal().rows == 20)
        manager.stop()
        print("PASS stop and reattach")

        let normal = TerminalManager(settings: settings)
        host.setFrameSize(CGSize(width: 1920, height: 1080))
        normal.attach(to: host)
        let full = host.subviews.compactMap { $0 as? LocalProcessTerminalView }.first!
        let before = full.getTerminal().cols
        host.setFrameSize(CGSize(width: 800, height: 600))
        normal.updateFrame(host.bounds)
        precondition(full.frame == host.bounds && full.getTerminal().cols < before)
        precondition(full.getTerminal().cols != 64)
        normal.stop()
        print("PASS saver geometry still follows host size")
    }
}
