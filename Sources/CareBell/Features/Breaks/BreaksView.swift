import CareBellCore
import SwiftUI

struct BreaksView: View {
    @ObservedObject var engine: ReminderEngine

    var body: some View {
        IntervalReminderEditorView(
            engine: engine,
            type: .breaks,
            title: "Break Reminder",
            subtitle: "Give your eyes and focus regular screen-free breathing room.",
            intervalPresets: [20, 30, 45, 60],
            showsMarkDone: false,
            config: $engine.data.breaks
        )
    }
}
