// SPDX-License-Identifier: Apache-2.0

/// What the app calls the device it runs on.
public enum Device {
    #if os(macOS)
    /// In the middle of a sentence.
    public static let this = "this Mac"
    /// At the start of a sentence.
    static let start = "This Mac"
    /// As the name of the model that runs there.
    static let title = "On This Mac"
    static let settings = "System Settings"
    #else
    public static let this = "this device"
    static let start = "This device"
    static let title = "On This Device"
    static let settings = "Settings"
    #endif
}
