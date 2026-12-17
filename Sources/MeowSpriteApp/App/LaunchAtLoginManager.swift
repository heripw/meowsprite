import Foundation
import ServiceManagement

@MainActor
public final class LaunchAtLoginManager: ObservableObject {
    @Published public private(set) var isEnabled: Bool = false
    @Published public private(set) var isSupportedInCurrentRunMode: Bool = false

    public init() {
        refresh()
    }

    public var isRunningAsAppBundle: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    public func refresh() {
        isSupportedInCurrentRunMode = isRunningAsAppBundle
        guard isRunningAsAppBundle else {
            isEnabled = false
            return
        }
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    public func setEnabled(_ enabled: Bool) {
        guard isRunningAsAppBundle else {
            isEnabled = false
            return
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Gracefully reflect actual SMAppService status on failure
        }
        refresh()
    }
}
