import AppKit
import CareBellCore
import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case dashboard
    case sleep
    case wakeup
    case water
    case walking
    case breaks
    case sounds
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .sleep: return "Sleep"
        case .wakeup: return "Wake-up"
        case .water: return "Water"
        case .walking: return "Walking"
        case .breaks: return "Breaks"
        case .sounds: return "Sounds"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .sleep: return ReminderType.sleep.systemImage
        case .wakeup: return ReminderType.wakeup.systemImage
        case .water: return ReminderType.water.systemImage
        case .walking: return ReminderType.walking.systemImage
        case .breaks: return ReminderType.breaks.systemImage
        case .sounds: return "waveform"
        case .settings: return "gearshape.fill"
        }
    }
}

final class CareBellAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep CareBell alive in the menu bar when the main window is closed.
        false
    }
}

@main
struct CareBellApp: App {
    @NSApplicationDelegateAdaptor(CareBellAppDelegate.self) private var appDelegate
    @StateObject private var engine = ReminderEngine()
    @State private var selection: SidebarSection? = .dashboard
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("CareBell", id: "main") {
            MainContentView(engine: engine, selection: $selection)
                .preferredColorScheme(CareBellTheme.colorScheme(for: engine.data.general.appearanceMode))
                .frame(minWidth: 820, minHeight: 560)
        }
        .defaultSize(width: 960, height: 660)

        MenuBarExtra {
            MenuBarContentView(engine: engine) {
                openMainWindow()
            }
            .preferredColorScheme(CareBellTheme.colorScheme(for: engine.data.general.appearanceMode))
        } label: {
            Image(systemName: engine.ringingAlarm != nil ? "bell.and.waves.left.and.right.fill" : "bell.fill")
                .accessibilityLabel("CareBell")
        }
        .menuBarExtraStyle(.window)
    }

    private func openMainWindow() {
        NSApp.setActivationPolicy(.regular)
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct MainContentView: View {
    @ObservedObject var engine: ReminderEngine
    @Binding var selection: SidebarSection?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Overview") {
                    sidebarRow(.dashboard)
                }
                Section("Routines") {
                    sidebarRow(.sleep)
                    sidebarRow(.wakeup)
                    sidebarRow(.water)
                    sidebarRow(.walking)
                    sidebarRow(.breaks)
                }
                Section("Preferences") {
                    sidebarRow(.sounds)
                    sidebarRow(.settings)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 240)
        } detail: {
            Group {
                switch selection ?? .dashboard {
                case .dashboard:
                    DashboardView(engine: engine) { dest in
                        selection = dest
                    }
                case .sleep:
                    SleepView(engine: engine)
                case .wakeup:
                    WakeUpView(engine: engine)
                case .water:
                    WaterView(engine: engine)
                case .walking:
                    WalkingView(engine: engine)
                case .breaks:
                    BreaksView(engine: engine)
                case .sounds:
                    SoundsView(engine: engine)
                case .settings:
                    SettingsView(engine: engine)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func sidebarRow(_ item: SidebarSection) -> some View {
        Label(item.title, systemImage: item.systemImage)
            .tag(item)
    }
}
