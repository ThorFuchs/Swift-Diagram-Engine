// SPDX-License-Identifier: Apache-2.0
import Foundation

/// FNV-1a: short, and equal in every process, for versions in cache keys. Not for security.
package struct StableHash {
    package private(set) var value: UInt64 = 0xcbf2_9ce4_8422_2325

    package init() {}

    package mutating func add(_ data: Data) {
        var hash = value
        data.withUnsafeBytes { bytes in
            for byte in bytes { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        }
        value = hash
    }

    /// The hash of the lines, in hexadecimal digits.
    package static func text(of lines: [String]) -> String {
        var hash = StableHash()
        hash.add(Data(lines.joined(separator: "\n").utf8))
        return String(hash.value, radix: 16)
    }
}
