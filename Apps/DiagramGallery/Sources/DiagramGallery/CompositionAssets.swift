import CompositionDiagrams
import CompositionLayout
import Foundation

/// The pictures that the Composition examples name.
///
/// Swift-Composition-Graphics never opens a file: a request names a picture by
/// its ID, and the host hands over the bytes. The gallery reads them from its
/// own bundle, as listed in `composition/assets.json`.
enum CompositionAssets {
    /// One entry of `assets.json`.
    struct Entry: Decodable {
        enum Kind: String, Decodable { case image, graphic }
        let assetID: String
        let kind: Kind
        let path: String
    }

    /// The pictures listed in `folder/assets.json`: PNG images and static SVG graphics.
    static func load(from folder: URL) throws -> LocalAssets {
        let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: folder.appendingPathComponent("assets.json")))
        var assets = LocalAssets()
        for entry in entries {
            let data = try Data(contentsOf: folder.appendingPathComponent(entry.path))
            switch entry.kind {
            case .image: try assets.addImage(entry.assetID, png: data)
            case .graphic: try assets.addGraphic(entry.assetID, svg: String(decoding: data, as: UTF8.self))
            }
        }
        return assets
    }

    /// How the gallery's Composition engine draws. Without readable pictures the
    /// examples that name one fail with the engine's own message.
    static let options: CompositionDiagramOptions = {
        var options = CompositionDiagramOptions()
        if let folder = Catalogue.examplesFolder?.appendingPathComponent("composition"), let assets = try? load(from: folder) {
            options.assets = assets
        }
        return options
    }()
}
