// ScreenshotMode.swift — DEBUG-only harness for App Store / marketing captures.
//
// Simulators can't turn on iCloud Drive, so a plain capture of the Matches screen
// shows the orange "iCloud unavailable" banner and toolbar icon. Launching a
// DEBUG build with `--screenshot-mode` makes the screen look as it does on a
// signed-in iPhone: the iCloud status reads `.backedUp`, and the transient
// export-reminder card and App Store review request stay hidden.
//
// Display only: backup pushes, restore and every stored setting behave exactly as
// without the argument. Release builds compile `isActive` to `false`, so the
// argument does nothing there. `ScreenshotTests` passes it on every launch.
import DeuceMateCore
import Foundation

enum ScreenshotMode {
    static let launchArgument = "--screenshot-mode"

    static let isActive: Bool = {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(launchArgument)
        #else
        false
        #endif
    }()

    /// The iCloud status to show: always `.backedUp` while capturing.
    static func displayed(_ status: ICloudBackupCopy) -> ICloudBackupCopy {
        isActive ? .backedUp : status
    }
}
