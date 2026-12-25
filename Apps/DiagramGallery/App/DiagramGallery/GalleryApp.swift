import SwiftUI
import DiagramGallery

/// Swift Diagram Gallery as a sandboxed Mac app: it reads and writes only
/// the files you choose. Drawing needs no network; only the advisor may ask
/// Private Cloud Compute, once Apple has granted the app its entitlement.
@main
struct GalleryApp: App {
    var body: some Scene {
        WindowGroup {
            GalleryView()
                .frame(minWidth: 980, minHeight: 620)
        }
        .defaultSize(width: 1440, height: 900)
        .commands { GalleryCommands() }
    }
}
