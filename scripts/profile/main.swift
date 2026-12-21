// Separate executable, built only by the profiling script on a macOS runner.
// Uses isolated preferences, never changes the clock or sleeps the host.
import AppKit
import Foundation
import os.signpost

final class ScenarioDelegate: NSObject, NSApplicationDelegate {
    private let suite = "ProgressProfile." + UUID().uuidString
    private let log = OSLog(subsystem: "local.ProgressProfile", category: .pointsOfInterest)
    private var controller: StatusItemController?

    func measure(_ name: StaticString, _ action: () -> Void) {
        os_signpost(.begin, log: log, name: name)
        let start = DispatchTime.now().uptimeNanoseconds
        action()
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        os_signpost(.end, log: log, name: name)
        print("PROBE \(name) \(elapsed) ns")
        fflush(stdout)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let prefs = UserDefaults(suiteName: suite)!
        let store = ProgressStore(defaults: prefs)
        measure("LaunchController") {
            controller = StatusItemController(store: store)
        }
        let midnight = Calendar.current.startOfDay(for: Date())
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            store.startDate = Calendar.current.date(byAdding: .day, value: -4, to: midnight)!
            store.endDate = Calendar.current.date(byAdding: .day, value: -3, to: midnight)!
            self.measure("SimulatedWake") {
                NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
            }
            precondition(store.endDate > Date())
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            store.startDate = Calendar.current.date(byAdding: .day, value: -1, to: midnight)!
            store.endDate = midnight
            let menu = NSMenu()
            self.measure("ExpiredMidnightRefresh") {
                self.controller?.menuWillOpen(menu)
            }
            precondition(store.startDate == midnight)
            precondition(store.endDate > Date())
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            prefs.removePersistentDomain(forName: self.suite)
            NSApp.terminate(nil)
        }
    }
}

let app = NSApplication.shared
let delegate = ScenarioDelegate()
app.delegate = delegate
app.run()
