import SwiftUI
import AppKit
import DiagramGallery

/// `swift run diagram-gallery` opens the gallery as a Mac app.
@main
struct GalleryMacApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate

    var body: some Scene {
        WindowGroup("Swift Diagram Gallery") {
            GalleryView().frame(minWidth: 980, minHeight: 620)
        }
        .defaultSize(width: 1440, height: 900)
        .commands { GalleryCommands() }
    }
}

/// A command-line executable starts as a background process; make it a
/// regular app with a Dock icon and bring its window to the front.
@MainActor final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }
}
