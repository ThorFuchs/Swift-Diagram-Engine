// SPDX-License-Identifier: Apache-2.0
// Measures the colours that Swift Charts gives to categories and numbers when a chart names none.
import AppKit
import Charts
import SwiftUI

@MainActor func pixels(_ view: some View, columns: Int, name: String) {
    let renderer = ImageRenderer(content: view.frame(width: CGFloat(columns) * 40, height: 40))
    guard let image = renderer.cgImage else { print("no image"); return }
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bytes = context.data!.assumingMemoryBound(to: UInt8.self)
    let row = image.height / 2
    let colors = (0..<columns).map { column -> String in
        let offset = (row * image.width + (column * 40 + 20) * image.width / (columns * 40)) * 4
        return String(format: "#%02X%02X%02X", bytes[offset], bytes[offset + 1], bytes[offset + 2])
    }
    print(name, colors.joined(separator: " "))
}

@MainActor func measure(_ scheme: ColorScheme) {
    for count in [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 16] {
        let chart = Chart(0..<count, id: \.self) { index in
            RectangleMark(xStart: .value("a", index), xEnd: .value("b", index + 1), yStart: .value("c", 0), yEnd: .value("d", 1))
                .foregroundStyle(by: .value("k", "category \(index)"))
        }
        .chartXAxis(.hidden).chartYAxis(.hidden).chartLegend(.hidden).chartXScale(domain: 0...count).chartYScale(domain: 0...1)
        .background(scheme == .dark ? Color.black : .white).environment(\.colorScheme, scheme)
        pixels(chart, columns: count, name: "categories \(scheme) \(count)")
    }
    for (name, low) in [("numbers 0...10", 0), ("numbers -5...5", -5)] {
        let chart = Chart(0..<11, id: \.self) { index in
            RectangleMark(xStart: .value("a", index), xEnd: .value("b", index + 1), yStart: .value("c", 0), yEnd: .value("d", 1))
                .foregroundStyle(by: .value("k", Double(index + low)))
        }
        .chartXAxis(.hidden).chartYAxis(.hidden).chartLegend(.hidden).chartXScale(domain: 0...11).chartYScale(domain: 0...1)
        .background(scheme == .dark ? Color.black : .white).environment(\.colorScheme, scheme)
        pixels(chart, columns: 11, name: "\(name) \(scheme)")
    }
    var environment = EnvironmentValues()
    environment.colorScheme = scheme
    let system: [(String, Color)] = [("red", .red), ("orange", .orange), ("yellow", .yellow), ("green", .green), ("mint", .mint), ("teal", .teal),
        ("cyan", .cyan), ("blue", .blue), ("indigo", .indigo), ("purple", .purple), ("pink", .pink), ("brown", .brown), ("gray", .gray)]
    for (name, color) in system {
        let c = color.resolve(in: environment)
        print("system", scheme, name, String(format: "#%02X%02X%02X", Int((c.red * 255).rounded()), Int((c.green * 255).rounded()), Int((c.blue * 255).rounded())))
    }
}

@main struct Probe {
    @MainActor static func main() {
        _ = NSApplication.shared
        print(ProcessInfo.processInfo.operatingSystemVersionString)
        measure(.light)
        measure(.dark)
    }
}
