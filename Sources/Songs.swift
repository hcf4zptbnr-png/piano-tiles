import Foundation

struct NoteEvent {
    let midi: Int
    let beats: Double
}

struct Level: Identifiable {
    let index: Int
    let name: String
    let notes: [NoteEvent]
    let speed: Double          // points per second
    var id: Int { index }
}

enum Songs {
    // 音符编码: 音名+八度:拍数，R 为休止。均为公版经典旋律。
    private static let raw: [(String, String)] = [
        ("小星星", "C4:1 C4:1 G4:1 G4:1 A4:1 A4:1 G4:2 F4:1 F4:1 E4:1 E4:1 D4:1 D4:1 C4:2 G4:1 G4:1 F4:1 F4:1 E4:1 E4:1 D4:2 G4:1 G4:1 F4:1 F4:1 E4:1 E4:1 D4:2 C4:1 C4:1 G4:1 G4:1 A4:1 A4:1 G4:2 F4:1 F4:1 E4:1 E4:1 D4:1 D4:1 C4:2"),
        ("欢乐颂", "E4:1 E4:1 F4:1 G4:1 G4:1 F4:1 E4:1 D4:1 C4:1 C4:1 D4:1 E4:1 E4:1.5 D4:0.5 D4:2 E4:1 E4:1 F4:1 G4:1 G4:1 F4:1 E4:1 D4:1 C4:1 C4:1 D4:1 E4:1 D4:1.5 C4:0.5 C4:2"),
        ("两只老虎", "C4:1 D4:1 E4:1 C4:1 C4:1 D4:1 E4:1 C4:1 E4:1 F4:1 G4:2 E4:1 F4:1 G4:2 G4:0.5 A4:0.5 G4:0.5 F4:0.5 E4:1 C4:1 G4:0.5 A4:0.5 G4:0.5 F4:0.5 E4:1 C4:1 C4:1 G3:1 C4:2 C4:1 G3:1 C4:2"),
        ("生日快乐", "G4:0.75 G4:0.25 A4:1 G4:1 C5:1 B4:2 G4:0.75 G4:0.25 A4:1 G4:1 D5:1 C5:2 G4:0.75 G4:0.25 G5:1 E5:1 C5:1 B4:1 A4:2 F5:0.75 F5:0.25 E5:1 C5:1 D5:1 C5:2"),
        ("致爱丽丝", "E5:0.5 D#5:0.5 E5:0.5 D#5:0.5 E5:0.5 B4:0.5 D5:0.5 C5:0.5 A4:1 R:0.5 C4:0.5 E4:0.5 A4:0.5 B4:1 R:0.5 E4:0.5 G#4:0.5 B4:0.5 C5:1 R:0.5 E4:0.5 E5:0.5 D#5:0.5 E5:0.5 D#5:0.5 E5:0.5 B4:0.5 D5:0.5 C5:0.5 A4:1 R:0.5 C4:0.5 E4:0.5 A4:0.5 B4:1"),
        ("卡农", "F#5:2 E5:2 D5:2 C#5:2 B4:2 A4:2 B4:2 C#5:2 D5:1 F#5:1 A5:1 G5:1 F#5:1 D5:1 F#5:1 E5:1 D5:1 C#5:1 B4:1 A4:1 G4:1 F#4:1 G4:1 E4:1"),
        ("铃儿响叮当", "E4:1 E4:1 E4:2 E4:1 E4:1 E4:2 E4:1 G4:1 C4:1.5 D4:0.5 E4:4 F4:1 F4:1 F4:1.5 F4:0.5 F4:1 E4:1 E4:0.5 E4:0.5 E4:1 D4:1 D4:1 E4:1 D4:2 G4:2"),
        ("玛丽有只小羊羔", "E4:1 D4:1 C4:1 D4:1 E4:1 E4:1 E4:2 D4:1 D4:1 D4:2 E4:1 G4:1 G4:2 E4:1 D4:1 C4:1 D4:1 E4:1 E4:1 E4:1 E4:1 D4:1 D4:1 E4:1 D4:1 C4:4"),
        ("伦敦桥", "G4:1.5 A4:0.5 G4:1 F4:1 E4:1 F4:1 G4:2 D4:1 E4:1 F4:2 E4:1 F4:1 G4:2 G4:1.5 A4:0.5 G4:1 F4:1 E4:1 F4:1 G4:2 D4:2 G4:1 E4:1 C4:4"),
        ("划船歌", "C4:1.5 C4:0.5 C4:1 D4:1 E4:2 E4:1 D4:1 E4:1 F4:1 G4:3 C5:0.5 C5:0.5 C5:0.5 G4:0.5 G4:0.5 G4:0.5 E4:0.5 E4:0.5 E4:0.5 C4:0.5 C4:0.5 C4:0.5 G4:1 F4:1 E4:1 D4:1 C4:3"),
        ("茉莉花", "E4:1 G4:1 A4:1.5 G4:0.5 E4:1 G4:1 E4:2 D4:1 E4:1 G4:1 A4:1.5 G4:0.5 E4:1 D4:1 C4:2 D4:1 G4:1 A4:1 C5:1 A4:1.5 G4:0.5 E4:1 G4:1 E4:1 D4:1 C4:1 D4:1 C4:2"),
        ("康定情歌", "A4:1 C5:1 D5:1.5 C5:0.5 A4:1 G4:1 A4:2 E4:1 G4:1 A4:1 C5:1 D5:3 A4:1 C5:1 D5:1.5 C5:0.5 A4:1 G4:1 A4:2 G4:1 E4:1 D4:1 E4:1 A4:3"),
        ("送别", "G4:1 E4:1 C4:1 D4:1 E4:3 R:1 E4:1 D4:1 C4:1 D4:1 E4:3 R:1 C4:1 E4:1 G4:1 G4:1 A4:1 G4:1 E4:1 C4:1 D4:3 R:1 G4:1 E4:1 C4:1 D4:1 E4:3"),
        ("摇篮曲", "E4:1 G4:1 G4:2 E4:1 G4:1 G4:2 E4:1 G4:1 C5:1 B4:1 A4:1 A4:1 G4:3 D4:1 E4:1 F4:1 D4:1 E4:1 F4:1 D4:1 F4:1 A4:1 G4:1 F4:1 E4:1 D4:1 C4:3"),
        ("奇异恩典", "G3:1 C4:2 E4:0.5 C4:0.5 E4:2 D4:1 C4:2 A3:1 G3:2 G3:1 C4:2 E4:0.5 C4:0.5 E4:2 D4:1 G4:3 E4:1 D4:2 C4:0.5 A3:0.5 C4:2 A3:1 G3:2"),
        ("绿袖子", "A4:1 C5:2 D5:1 E5:1.5 F5:0.5 E5:1 D5:2 B4:1 G4:1 A4:1 B4:1 C5:1 A4:2 A4:1 G#4:2 A4:1 B4:1 G#4:1 E4:2"),
        ("友谊地久天长", "C4:1 F4:1.5 F4:0.5 F4:1 A4:1 G4:1.5 F4:0.5 G4:1 A4:1 F4:1.5 F4:0.5 A4:1 C5:1 D5:2 D5:1 C5:1.5 A4:0.5 F4:1 G4:1 A4:1 F4:1 D4:1 D4:1 C4:1 F4:2"),
        ("平安夜", "G4:1.5 A4:0.5 G4:1 E4:3 G4:1.5 A4:0.5 G4:1 E4:3 D5:2 D5:1 B4:3 C5:2 C5:1 G4:3 A4:2 C5:1.5 B4:0.5 A4:1 G4:1.5 A4:0.5 G4:1 E4:3"),
        ("圣诞树", "C4:1 F4:1.5 F4:0.5 G4:1 F4:1 E4:1 D4:1 C4:1 C4:1 D4:1 E4:1 F4:2 F4:2 C4:1 F4:1.5 F4:0.5 G4:1 F4:1 E4:1 D4:1 C4:1 C4:1 D4:1 E4:1 F4:2"),
        ("土耳其进行曲", "B4:0.5 A4:0.5 G#4:0.5 A4:1 C5:1 R:0.5 D5:0.5 C5:0.5 B4:0.5 C5:1 E5:1 R:0.5 F5:0.5 E5:0.5 D#5:0.5 E5:0.5 B4:0.5 G#4:0.5 B4:0.5 A4:2"),
        ("G大调小步舞曲", "D5:1 G4:0.5 A4:0.5 B4:0.5 C5:0.5 D5:1 G4:1 G4:1 E5:1 C5:0.5 D5:0.5 E5:0.5 F#5:0.5 G5:1 G4:1 G4:1 C5:1 D5:0.5 C5:0.5 B4:0.5 A4:0.5 B4:1 C5:0.5 B4:0.5 A4:0.5 B4:0.5 A4:2"),
        ("命运交响曲", "G4:0.5 G4:0.5 G4:0.5 E4:2 R:0.5 F4:0.5 F4:0.5 F4:0.5 D4:2 R:0.5 G4:0.5 G4:0.5 G4:0.5 E4:2 F4:0.5 F4:0.5 F4:0.5 D4:2"),
        ("蓝色多瑙河", "C4:1 E4:1 G4:1 C5:2 E5:1 C5:2 G4:1 C4:1 E4:1 G4:1 C5:2 E5:1 D5:2 B4:1 D5:1 F5:1.5 E5:0.5 D5:1 C5:1 B4:1 A4:1 G4:1 F#4:1 G4:2"),
        ("天鹅湖", "A4:1 E5:1.5 D5:0.5 C5:1 B4:1 C5:1 D5:1 E5:1 A4:2 A4:1 E5:1.5 D5:0.5 C5:1 B4:1 C5:1 B4:1 A4:3"),
        ("卡门序曲", "A4:0.5 D5:0.5 D5:0.5 D5:0.5 C#5:0.5 D5:0.5 E5:0.5 F5:0.5 E5:0.5 D5:0.5 C#5:0.5 B4:0.5 A4:0.5 G4:0.5 F#4:0.5 E4:0.5 D4:1 A4:1 D5:2"),
        ("扬基歌", "C4:1 C4:1 D4:1 E4:1 C4:1 E4:1 D4:2 C4:1 C4:1 D4:1 E4:1 C4:2 B3:2 C4:1 C4:1 D4:1 E4:1 F4:1 E4:1 D4:1 C4:1 B3:1 G3:1 A3:1 B3:1 C4:2 C4:2")
    ]

    private static func parse(_ s: String, transpose: Int) -> [NoteEvent] {
        let base: [String: Int] = ["C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5,
                                   "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11]
        return s.split(separator: " ").compactMap { token in
            let parts = token.split(separator: ":")
            guard parts.count == 2, let beats = Double(parts[1]) else { return nil }
            let name = String(parts[0])
            if name == "R" { return NoteEvent(midi: -1, beats: beats) }
            guard let octave = Int(String(name.last ?? "4")) else { return nil }
            let pitch = String(name.dropLast())
            guard let semi = base[pitch] else { return nil }
            return NoteEvent(midi: (octave + 1) * 12 + semi + transpose, beats: beats)
        }
    }

    /// 26 首原曲 + 变速/变调轮次，生成 100 关，速度随关卡递增
    static let levels: [Level] = {
        var result: [Level] = []
        var round = 0
        while result.count < 100 {
            for (name, melody) in raw {
                if result.count >= 100 { break }
                let idx = result.count
                let transpose = [0, 2, -2, 4][round % 4]
                let displayName = round == 0 ? name : "\(name) · \(round + 1)"
                let speed = 260.0 + Double(idx) * 4.5 + Double(round) * 30.0
                result.append(Level(index: idx, name: displayName,
                                    notes: parse(melody, transpose: transpose),
                                    speed: speed))
            }
            round += 1
        }
        return result
    }()
}
