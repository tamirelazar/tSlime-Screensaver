// Native Wallpaper extension. XPC shims and settings models are adapted
// from Aerial 2fcb2b8; see AERIAL-LICENSE.
import AppKit
import ExtensionFoundation
import Foundation
import ImageIO
import os
import QuartzCore

private let wallpaperLogger = Logger(subsystem: "net.aerialscreensaver.AppexSaverMinimal.WallpaperExtension", category: "live")

func debugLog(_ message: String) {
    wallpaperLogger.notice("\(message, privacy: .public)")
}

private struct Destination {
    let size: CGSize
    let scale: CGFloat
    let displayID: UInt32?
    let isPreview: Bool
    let mode: String
}

private func destination(from request: Any?) -> Destination {
    let inner = (request as? NSObject).flatMap { Mirror(reflecting: $0).children.first?.value }
    var size = CGSize(width: 1920, height: 1080)
    var scale: CGFloat = 2
    var displayID: UInt32?
    var isPreview = false
    var mode = "?"
    if let inner {
        for field in Mirror(reflecting: inner).children {
            switch field.label {
            case "destination":
                for geometry in Mirror(reflecting: field.value).children {
                    switch geometry.label {
                    case "size": size = geometry.value as? CGSize ?? size
                    case "scaleFactor": scale = geometry.value as? CGFloat ?? scale
                    case "directDisplayID": displayID = geometry.value as? UInt32
                    default: break
                    }
                }
            case "isPreview": isPreview = field.value as? Bool ?? false
            case "presentationMode": mode = String(describing: field.value)
            default: break
            }
        }
    }
    return Destination(size: size, scale: scale, displayID: displayID,
                       isPreview: isPreview, mode: mode)
}

private final class Surface {
    let context: CAContext
    let metal: NativeMetal
    init(context: CAContext, metal: NativeMetal) {
        self.context = context; self.metal = metal
    }
}

// Keep contexts alive across WallpaperAgent's connection churn.
private var surfaces: [String: Surface] = [:]
private var serial = 0

private func onMain<T>(_ body: () -> T) -> T {
    if Thread.isMainThread { return body() }
    return DispatchQueue.main.sync(execute: body)
}

private func idString(_ id: Any?) -> String {
    guard let id else { return "nil" }
    let value = String(describing: Mirror(reflecting: id).children.first?.value ?? id)
    if let range = value.range(of: "[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}",
                               options: .regularExpression) {
        return String(value[range])
    }
    return value
}

@objc final class WallpaperHandler: NSObject {
    @objc func acquire(withId id: Any?, request: Any?,
                       reply: @escaping (Any?, Error?) -> Void) {
        let number = onMain { () -> Int in
            serial += 1
            return serial
        }
        let dest = destination(from: request)
        let key = idString(id)
        let marker = "A\(number) P\(dest.isPreview ? 1 : 0) \(dest.mode)"
        debugLog("ACQUIRE \(marker) id=\(key) destination=\(dest.size) scale=\(dest.scale) displayID=\(dest.displayID.map(String.init) ?? "nil")")

        var options: [String: Any] = ["contentsScale": dest.scale]
        if let displayID = dest.displayID { options["displayId"] = displayID }
        guard let context = CAContext.remoteContext(withOptions: options) as? CAContext,
              context.contextId != 0 else {
            reply(nil, NSError(domain: "OozelWallpaperExtension", code: 1))
            return
        }

        let metal = onMain {
            let metal = NativeMetal(size: dest.size, scale: dest.scale, preview: dest.isPreview)
            context.layer = metal.layer
            CATransaction.flush()
            return metal
        }
        guard let response = createRemoteContextXPC(contextId: context.contextId) else {
            reply(nil, NSError(domain: "OozelWallpaperExtension", code: 2))
            return
        }
        onMain {
            if let previous = surfaces.updateValue(Surface(context: context, metal: metal), forKey: key) {
                previous.metal.stop()
            }
        }
        DispatchQueue.main.async { metal.start() }
        debugLog("READY \(marker) context=\(context.contextId) options=\(options) root=\(metal.root.frame)@\(metal.layer.contentsScale)")
        reply(response, nil)
    }

    @objc func update(withId id: Any?, request: Any?, reply: @escaping (Error?) -> Void) {
        let key = idString(id)
        let dest = destination(from: request)
        onMain {
            if let surface = surfaces[key] {
                surface.metal.update(size: dest.size, scale: dest.scale)
                CATransaction.flush()
                debugLog("UPDATE id=\(key) destination=\(dest.size)@\(dest.scale) root=\(surface.metal.root.frame)")
            } else {
                debugLog("UPDATE missing id=\(key) destination=\(dest.size)@\(dest.scale)")
            }
        }
        reply(nil)
    }

    @objc func invalidate(withId id: Any?, reply: @escaping (Error?) -> Void) {
        let key = idString(id)
        onMain {
            surfaces.removeValue(forKey: key)?.metal.stop()
        }
        debugLog("INVALIDATE id=\(key)")
        reply(nil)
    }

    @objc func provideSettingsViewModels(withContentTypes types: Any?,
                                         reply: @escaping (Any?, Error?) -> Void) {
        Task {
            let models = await buildSettingsViewModelsXPC()
            debugLog("SETTINGS models=\(models == nil ? "nil" : "ready")")
            reply(models, models == nil ? NSError(domain: "OozelWallpaperExtension", code: 3) : nil)
        }
    }

    @objc func snapshot(withId id: Any?, reply: @escaping (Any?, Error?) -> Void) {
        reply(nil, nil)
    }

    @objc func addChoiceRequest(withChoiceRequest request: Any?, onBehalfOfProcess process: Any?,
                                reply: @escaping (Any?, Error?) -> Void) {
        reply(nil, nil)
    }

    @objc func removeChoiceRequest(withChoiceRequest request: Any?,
                                   reply: @escaping (Error?) -> Void) { reply(nil) }

    @objc func selectedChoicesDidChange(for id: Any?,
                                        reply: @escaping (Error?) -> Void) { reply(nil) }

    @objc func invokeContextMenuAction(withMenuItemID item: Any?, groupItemID group: Any?,
                                       reply: @escaping (Error?) -> Void) {
        let menuItemID = item as? String
        debugLog("CONTEXT MENU item=\(menuItemID ?? "nil") group=\(group as? String ?? "nil")")
        if menuItemID == tuneMenuItemID {
            let opened = NSWorkspace.shared.open(tuneURL)
            debugLog("CONTEXT MENU open \(tuneURL) = \(opened)")
        }
        reply(nil)
    }

    @objc func isChoiceDownloaded(with choice: Any?,
                                  reply: @escaping (Bool, Error?) -> Void) { reply(true, nil) }

    @objc func download(withChoiceID choice: Any?, reply: @escaping (Error?) -> Void) -> Any? {
        reply(nil)
        return nil
    }

    @objc func pauseDownload(for choice: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    @objc func cancelDownload(for choice: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    @objc func resumeDownload(for choice: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }
    @objc func removeDownload(for choice: Any?, reply: @escaping (Error?) -> Void) { reply(nil) }

    @objc func migrateSelectedChoice(for id: Any?,
                                     reply: @escaping (Any?, Error?) -> Void) { reply(nil, nil) }
    @objc func migrate(from old: Any?, to new: Any?,
                       reply: @escaping (Error?) -> Void) { reply(nil) }
    @objc func skipShuffledContent(withId id: Any?,
                                   reply: @escaping (Error?) -> Void) { reply(nil) }
    @objc func canSkipShuffledContent(withId id: Any?,
                                      reply: @escaping (Bool, Error?) -> Void) { reply(false, nil) }
    @objc func handleDebugRequest(for request: Any?,
                                  reply: @escaping (Any?, Error?) -> Void) { reply(nil, nil) }
    @objc func handleNotification(withNamed name: Any?,
                                  reply: @escaping (Error?) -> Void) { reply(nil) }
}

struct WallpaperConfiguration: AppExtensionConfiguration {
    func accept(connection: NSXPCConnection) -> Bool {
        let interface = NSXPCInterface(with: WallpaperExtensionXPCProtocol.self)
        let names = ["WallpaperIDXPC", "WallpaperCreationRequestXPC",
                     "WallpaperUpdateRequestXPC", "WallpaperRemoteContextXPC",
                     "WallpaperSnapshotXPC", "WallpaperContentTypeSetXPC",
                     "WallpaperSettingsViewModelsXPC", "WallpaperChoiceIDXPC",
                     "WallpaperChoiceIDsXPC", "WallpaperExtensionChoiceRequestXPC",
                     "WallpaperChoiceRequestAdditionResultXPC", "WallpaperDebugRequestXPC",
                     "WallpaperDebugResponseXPC", "WallpaperMigrationVersionXPC",
                     "AuditTokenXPC"]
        let types = NSMutableSet()
        for name in names { if let cls = objc_getClass(name) { types.add(cls) } }
        for cls: AnyClass in [NSString.self, NSNumber.self, NSData.self, NSArray.self,
                              NSDictionary.self, NSURL.self, NSError.self] { types.add(cls) }
        let classes = Set(types.compactMap { $0 as? AnyHashable })
        let selectors: [(Selector, Int, Bool)] = [
            (#selector(WallpaperHandler.acquire(withId:request:reply:)), 0, false),
            (#selector(WallpaperHandler.acquire(withId:request:reply:)), 1, false),
            (#selector(WallpaperHandler.acquire(withId:request:reply:)), 0, true),
            (#selector(WallpaperHandler.update(withId:request:reply:)), 0, false),
            (#selector(WallpaperHandler.update(withId:request:reply:)), 1, false),
            (#selector(WallpaperHandler.invalidate(withId:reply:)), 0, false),
            (#selector(WallpaperHandler.snapshot(withId:reply:)), 0, false),
            (#selector(WallpaperHandler.snapshot(withId:reply:)), 0, true),
            (#selector(WallpaperHandler.provideSettingsViewModels(withContentTypes:reply:)), 0, false),
            (#selector(WallpaperHandler.provideSettingsViewModels(withContentTypes:reply:)), 0, true),
            (#selector(WallpaperHandler.addChoiceRequest(withChoiceRequest:onBehalfOfProcess:reply:)), 0, false),
            (#selector(WallpaperHandler.addChoiceRequest(withChoiceRequest:onBehalfOfProcess:reply:)), 1, false),
            (#selector(WallpaperHandler.addChoiceRequest(withChoiceRequest:onBehalfOfProcess:reply:)), 0, true),
            (#selector(WallpaperHandler.removeChoiceRequest(withChoiceRequest:reply:)), 0, false),
            (#selector(WallpaperHandler.selectedChoicesDidChange(for:reply:)), 0, false),
            (#selector(WallpaperHandler.invokeContextMenuAction(withMenuItemID:groupItemID:reply:)), 0, false),
            (#selector(WallpaperHandler.invokeContextMenuAction(withMenuItemID:groupItemID:reply:)), 1, false),
            (#selector(WallpaperHandler.isChoiceDownloaded(with:reply:)), 0, false),
            (#selector(WallpaperHandler.download(withChoiceID:reply:)), 0, false),
            (#selector(WallpaperHandler.pauseDownload(for:reply:)), 0, false),
            (#selector(WallpaperHandler.cancelDownload(for:reply:)), 0, false),
            (#selector(WallpaperHandler.resumeDownload(for:reply:)), 0, false),
            (#selector(WallpaperHandler.removeDownload(for:reply:)), 0, false),
            (#selector(WallpaperHandler.migrateSelectedChoice(for:reply:)), 0, false),
            (#selector(WallpaperHandler.migrateSelectedChoice(for:reply:)), 0, true),
            (#selector(WallpaperHandler.migrate(from:to:reply:)), 0, false),
            (#selector(WallpaperHandler.migrate(from:to:reply:)), 1, false),
            (#selector(WallpaperHandler.skipShuffledContent(withId:reply:)), 0, false),
            (#selector(WallpaperHandler.canSkipShuffledContent(withId:reply:)), 0, false),
            (#selector(WallpaperHandler.handleDebugRequest(for:reply:)), 0, false),
            (#selector(WallpaperHandler.handleDebugRequest(for:reply:)), 0, true),
            (#selector(WallpaperHandler.handleNotification(withNamed:reply:)), 0, false),
        ]
        for (selector, index, reply) in selectors {
            interface.setClasses(classes, for: selector, argumentIndex: index, ofReply: reply)
        }
        connection.exportedInterface = interface
        connection.exportedObject = WallpaperHandler()
        connection.remoteObjectInterface = NSXPCInterface(with: WallpaperExtensionProxyXPCProtocol.self)
        connection.resume()
        debugLog("XPC accepted pid=\(connection.processIdentifier)")
        return true
    }
}

@main final class OozelWallpaperExtension: NSObject, AppExtension {
    override required init() {
        super.init()
        _ = dlopen("/System/Library/PrivateFrameworks/WallpaperExtensionKit.framework/WallpaperExtensionKit", RTLD_NOW)
        debugLog("INIT pid=\(ProcessInfo.processInfo.processIdentifier)")
    }

    var configuration: some AppExtensionConfiguration { WallpaperConfiguration() }
}
