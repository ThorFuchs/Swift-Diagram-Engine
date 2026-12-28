import SwiftUI
import DiagramGallery

/// Swift Diagram Gallery as a sandboxed app for Mac, iPhone and iPad: it reads and writes only
/// the files you choose. Drawing needs no network; only the advisor may ask
/// Private Cloud Compute, once Apple has granted the app its entitlement.
@main
struct GalleryApp: App {
    var body: some Scene {
        WindowGroup {
            GalleryView()
                #if os(macOS)
                .frame(minWidth: 980, minHeight: 620)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1440, height: 900)
        #endif
        .commands { GalleryCommands() }
    }
}
