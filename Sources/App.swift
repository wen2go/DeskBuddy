import AppKit

@main struct DeskBuddy {
    @MainActor static func main() {
        let app = NSApplication.shared
        let desktop = Desktop()
        app.delegate = desktop
        withExtendedLifetime(desktop) { app.run() }
    }
}
