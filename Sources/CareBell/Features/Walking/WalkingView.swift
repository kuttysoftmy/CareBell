import CareBellCore
import SwiftUI

struct WalkingView: View {
    @ObservedObject var engine: ReminderEngine

    private let friendlyPrompts = [
        "Stand up, stretch your legs, and take a short walk.",
        "Time for a 3-minute walk — recharge your energy.",
        "Step away from the desk and stretch your shoulders."
    ]

    var body: some View {
        VStack(spacing: 0) {
            IntervalReminderEditorView(
                engine: engine,
                type: .walking,
                title: "Walking Reminder",
                subtitle: "Friendly cues to stand up, move, and keep circulation healthy.",
                intervalPresets: [45, 60, 90, 120],
                showsMarkDone: false,
                config: $engine.data.walking
            )
            .overlay(alignment: .bottomTrailing) {
                Menu("Prompt Ideas") {
                    ForEach(friendlyPrompts, id: \.self) { prompt in
                        Button(prompt) {
                            engine.data.walking.message = prompt
                            engine.commitChanges()
                        }
                    }
                }
                .padding(.trailing, 32)
                .padding(.bottom, 16)
            }
        }
    }
}
