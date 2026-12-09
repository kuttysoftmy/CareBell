import CareBellCore
import SwiftUI

struct SoundsView: View {
    @ObservedObject var engine: ReminderEngine

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CareCard {
                    HStack(spacing: 14) {
                        Image(systemName: "waveform")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(CareBellTheme.sageAccent)
                            .frame(width: 44, height: 44)
                            .background(CareBellTheme.sageSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Sounds & Tones")
                                .font(.title2.weight(.semibold))
                            Text("Synthesized, offline-bundled wellness chimes and alarm bells.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if engine.soundManager.isPlaying {
                            Button {
                                engine.soundManager.stop()
                            } label: {
                                Label("Stop Playback", systemImage: "stop.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(CareBellTheme.warmAmber)
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Master Audio Control")
                            .font(.headline)

                        Toggle(isOn: Binding(
                            get: { engine.data.general.soundEnabled },
                            set: { val in
                                engine.data.general.soundEnabled = val
                                if !val { engine.soundManager.stop() }
                                engine.commitChanges()
                            }
                        )) {
                            Text("Enable Reminder & Alarm Sounds")
                        }
                        .tint(CareBellTheme.sageAccent)

                        HStack(spacing: 12) {
                            Text("Master Volume")
                            Spacer()
                            Slider(value: Binding(
                                get: { engine.data.general.masterVolume },
                                set: { val in
                                    engine.data.general.masterVolume = val
                                    engine.soundManager.updateVolume(val)
                                }
                            ), in: 0.0...1.0, onEditingChanged: { editing in
                                if !editing { engine.commitChanges() }
                            })
                            .frame(width: 220)
                            .tint(CareBellTheme.sageAccent)
                            Text("\(Int(engine.data.general.masterVolume * 100))%")
                                .font(.caption.monospacedDigit())
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                }

                CareCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Bundled Sound Library")
                            .font(.headline)

                        ForEach(SoundChoice.allCases) { sound in
                            let playingThis = engine.soundManager.isPlaying && engine.soundManager.currentlyPlayingSound == sound
                            HStack(spacing: 12) {
                                Image(systemName: playingThis ? "speaker.wave.3.fill" : "music.note")
                                    .foregroundStyle(playingThis ? CareBellTheme.sageAccent : .secondary)
                                    .frame(width: 24)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sound.displayName)
                                        .font(.body.weight(.medium))
                                    Text(sound.description)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Button {
                                    if playingThis {
                                        engine.soundManager.stop()
                                    } else {
                                        engine.previewSound(sound)
                                    }
                                } label: {
                                    Label(playingThis ? "Stop" : "Play", systemImage: playingThis ? "stop.fill" : "play.fill")
                                }
                                .buttonStyle(.bordered)
                            }
                            .padding(.vertical, 4)

                            if sound != SoundChoice.allCases.last {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(CareBellTheme.warmIvoryBackground)
    }
}
