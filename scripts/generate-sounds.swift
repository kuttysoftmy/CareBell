#!/usr/bin/env swift
import Foundation

struct Note {
    let freq: Double
    let start: Double
    let duration: Double
    let amp: Double
}

func writeWav(to url: URL, duration totalSeconds: Double, sampleRate: Int = 44100, notes: [Note], harmonicWeights: [(Double, Double)]) throws {
    let sampleCount = Int(totalSeconds * Double(sampleRate))
    var samples = [Int16](repeating: 0, count: sampleCount)

    for i in 0..<sampleCount {
        let t = Double(i) / Double(sampleRate)
        var value = 0.0
        for note in notes {
            let localT = t - note.start
            if localT >= 0 && localT < note.duration {
                let attack = min(1.0, localT / 0.025)
                let decay = exp(-3.4 * (localT / note.duration))
                let fadeOut = min(1.0, (note.duration - localT) / 0.08)
                let env = attack * decay * fadeOut
                var wave = 0.0
                for (mult, weight) in harmonicWeights {
                    wave += weight * sin(2.0 * Double.pi * note.freq * mult * localT)
                }
                value += note.amp * env * wave
            }
        }
        let clamped = max(-0.95, min(0.95, value))
        samples[i] = Int16(clamped * 32767.0)
    }

    var data = Data()
    func appendString(_ s: String) { data.append(s.data(using: .ascii)!) }
    func appendUInt32(_ v: UInt32) {
        var le = v.littleEndian
        data.append(Data(bytes: &le, count: 4))
    }
    func appendUInt16(_ v: UInt16) {
        var le = v.littleEndian
        data.append(Data(bytes: &le, count: 2))
    }

    let subchunk2Size = UInt32(sampleCount * 2)
    let chunkSize = UInt32(36) + subchunk2Size

    appendString("RIFF")
    appendUInt32(chunkSize)
    appendString("WAVE")
    appendString("fmt ")
    appendUInt32(16)
    appendUInt16(1) // PCM
    appendUInt16(1) // Mono
    appendUInt32(UInt32(sampleRate))
    appendUInt32(UInt32(sampleRate * 2))
    appendUInt16(2)
    appendUInt16(16)
    appendString("data")
    appendUInt32(subchunk2Size)

    samples.withUnsafeBufferPointer { ptr in
        data.append(UnsafeBufferPointer(start: UnsafeRawPointer(ptr.baseAddress!).assumingMemoryBound(to: UInt8.self), count: sampleCount * 2))
    }

    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
}

let outDirPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath + "/Sources/CareBellCore/Resources/Sounds"
let outDir = URL(fileURLWithPath: outDirPath)

let bellHarmonics: [(Double, Double)] = [(1.0, 0.65), (2.0, 0.22), (3.0, 0.09), (4.0, 0.04)]
let warmHarmonics: [(Double, Double)] = [(1.0, 0.72), (2.0, 0.20), (3.0, 0.08)]

try writeWav(
    to: outDir.appendingPathComponent("gentle_chime.wav"),
    duration: 2.6,
    notes: [
        Note(freq: 523.25, start: 0.00, duration: 1.5, amp: 0.42),
        Note(freq: 659.25, start: 0.28, duration: 1.5, amp: 0.36),
        Note(freq: 783.99, start: 0.56, duration: 1.6, amp: 0.34),
        Note(freq: 987.77, start: 0.84, duration: 1.6, amp: 0.26)
    ],
    harmonicWeights: bellHarmonics
)

try writeWav(
    to: outDir.appendingPathComponent("morning_bell.wav"),
    duration: 3.2,
    notes: [
        Note(freq: 349.23, start: 0.00, duration: 1.2, amp: 0.45),
        Note(freq: 440.00, start: 0.22, duration: 1.2, amp: 0.40),
        Note(freq: 523.25, start: 0.44, duration: 1.3, amp: 0.40),
        Note(freq: 698.46, start: 0.68, duration: 1.8, amp: 0.38),
        Note(freq: 523.25, start: 1.45, duration: 1.2, amp: 0.36),
        Note(freq: 698.46, start: 1.70, duration: 1.4, amp: 0.36)
    ],
    harmonicWeights: bellHarmonics
)

try writeWav(
    to: outDir.appendingPathComponent("soft_brook.wav"),
    duration: 2.0,
    notes: [
        Note(freq: 587.33, start: 0.00, duration: 0.9, amp: 0.36),
        Note(freq: 739.99, start: 0.20, duration: 0.9, amp: 0.34),
        Note(freq: 880.00, start: 0.42, duration: 1.3, amp: 0.34)
    ],
    harmonicWeights: warmHarmonics
)

try writeWav(
    to: outDir.appendingPathComponent("forest_harp.wav"),
    duration: 2.4,
    notes: [
        Note(freq: 392.00, start: 0.00, duration: 1.2, amp: 0.38),
        Note(freq: 493.88, start: 0.18, duration: 1.2, amp: 0.35),
        Note(freq: 587.33, start: 0.36, duration: 1.2, amp: 0.34),
        Note(freq: 659.25, start: 0.54, duration: 1.3, amp: 0.30),
        Note(freq: 783.99, start: 0.72, duration: 1.5, amp: 0.28)
    ],
    harmonicWeights: warmHarmonics
)

try writeWav(
    to: outDir.appendingPathComponent("crisp_pulse.wav"),
    duration: 1.8,
    notes: [
        Note(freq: 440.00, start: 0.00, duration: 1.2, amp: 0.42),
        Note(freq: 659.25, start: 0.32, duration: 1.3, amp: 0.34)
    ],
    harmonicWeights: bellHarmonics
)

print("Generated 5 CareBell WAV sound files in \(outDir.path)")
