import CareBellCore
import SwiftUI

struct WaterView: View {
    @ObservedObject var engine: ReminderEngine

    var body: some View {
        IntervalReminderEditorView(
            engine: engine,
            type: .water,
            title: "Water Reminder",
            subtitle: "Gentle hydration prompts during active hours, paused during Quiet Hours.",
            intervalPresets: [30, 45, 60, 90],
            showsMarkDone: true,
            config: $engine.data.water
        )
    }
}
