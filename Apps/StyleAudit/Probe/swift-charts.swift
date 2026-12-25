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

/// Plain charts without any style of their own, as pictures: what Apple does at the zero line, with stacks, lines and sectors.
@MainActor func pictures(_ scheme: ColorScheme, to folder: URL) throws {
    let names = ["North", "South", "West", "East", "Centre"], values = [12.0, -7, 18, -3, 9]
    let parts = ["A", "B", "C", "D", "E", "F", "G"]
    func save(_ name: String, _ chart: some View) throws {
        let renderer = ImageRenderer(content: chart.padding().frame(width: 420, height: 280)
            .background(scheme == .dark ? Color.black : .white).environment(\.colorScheme, scheme))
        renderer.scale = 2
        guard let image = renderer.cgImage, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        try data.write(to: folder.appending(path: "swift-charts-\(name)-\(scheme).png"))
    }
    try save("bars", Chart(0..<5, id: \.self) { BarMark(x: .value("Region", names[$0]), y: .value("Value", abs(values[$0]))) })
    try save("bars-zero-line", Chart(0..<5, id: \.self) { BarMark(x: .value("Region", names[$0]), y: .value("Change", values[$0])) })
    try save("bars-horizontal-zero-line", Chart(0..<5, id: \.self) { BarMark(x: .value("Change", values[$0]), y: .value("Region", names[$0])) })
    try save("bars-labelled", Chart(0..<5, id: \.self) { index in
        BarMark(x: .value("Region", names[index]), y: .value("Value", abs(values[index])))
            .annotation(position: .overlay) { Text(abs(values[index]), format: .number).foregroundStyle(.white) }
    })
    try save("stack", Chart(0..<35, id: \.self) { index in
        BarMark(x: .value("Region", names[index % 5]), y: .value("Value", Double(index * 7 % 11 + 3))).foregroundStyle(by: .value("Part", parts[index / 5]))
    })
    try save("grouped", Chart(0..<15, id: \.self) { index in
        BarMark(x: .value("Region", names[index % 5]), y: .value("Value", Double(index * 7 % 11 + 3))).foregroundStyle(by: .value("Part", parts[index / 5]))
            .position(by: .value("Part", parts[index / 5]))
    })
    try save("lines", Chart(0..<56, id: \.self) { index in
        LineMark(x: .value("Day", index % 8), y: .value("Value", sin(Double(index % 8) / 2 + Double(index / 8)) * 4 + Double(index / 8)))
            .foregroundStyle(by: .value("Part", parts[index / 8]))
    })
    try save("sectors", Chart(0..<7, id: \.self) { index in
        SectorMark(angle: .value("Value", Double(7 - index)), innerRadius: .ratio(0.6), angularInset: 1.5).cornerRadius(4)
            .foregroundStyle(by: .value("Part", parts[index]))
    })
}

@main struct Probe {
    @MainActor static func main() {
        _ = NSApplication.shared
        print(ProcessInfo.processInfo.operatingSystemVersionString)
        measure(.light)
        measure(.dark)
        if let path = CommandLine.arguments.dropFirst().first {
            let folder = URL(filePath: path, directoryHint: .isDirectory)
            do { for scheme in [ColorScheme.light, .dark] { try pictures(scheme, to: folder) } } catch { print(error) }
        }
    }
}
