import SwiftUI
import AVFoundation

// MARK: - 合成钢琴音
final class PianoSynth {
    static let shared = PianoSynth()
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var cache: [Int: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private let sampleRate = 44100.0

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: nil)
            players.append(p)
        }
        try? engine.start()
    }

    func play(midi: Int) {
        guard midi >= 0 else { return }
        if !engine.isRunning { try? engine.start() }
        let buffer = cache[midi] ?? makeBuffer(midi: midi)
        cache[midi] = buffer
        let player = players[nextPlayer % players.count]
        nextPlayer += 1
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
    }

    private func makeBuffer(midi: Int) -> AVAudioPCMBuffer {
        let freq = 440.0 * pow(2.0, Double(midi - 69) / 12.0)
        let duration = 1.4
        let frames = AVAudioFrameCount(sampleRate * duration)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let data = buffer.floatChannelData![0]
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let decay = exp(-3.2 * t)
            var v = sin(2 * Double.pi * freq * t)
            v += 0.45 * sin(2 * Double.pi * freq * 2 * t) * exp(-2.0 * t)
            v += 0.18 * sin(2 * Double.pi * freq * 3 * t) * exp(-3.0 * t)
            v += 0.06 * sin(2 * Double.pi * freq * 4.2 * t) * exp(-5.0 * t)
            data[i] = Float(v * decay * 0.55)
        }
        return buffer
    }
}

// MARK: - 成绩保存
enum Progress {
    static func bestScore(_ level: Int) -> Int {
        UserDefaults.standard.integer(forKey: "best-\(level)")
    }
    static func stars(_ level: Int) -> Int {
        UserDefaults.standard.integer(forKey: "stars-\(level)")
    }
    static func save(level: Int, score: Int, stars: Int) {
        if score > bestScore(level) {
            UserDefaults.standard.set(score, forKey: "best-\(level)")
        }
        if stars > self.stars(level) {
            UserDefaults.standard.set(stars, forKey: "stars-\(level)")
        }
    }
    static var unlocked: Int {
        get { max(1, UserDefaults.standard.integer(forKey: "unlocked")) }
        set { UserDefaults.standard.set(newValue, forKey: "unlocked") }
    }
}

// MARK: - 游戏
struct Tile: Identifiable {
    let id: Int
    let column: Int
    let top: Double      // 距离谱面起点的距离（点），向下为正
    let height: Double
    let midi: Int
    var hit = false
}

struct GameView: View {
    let level: Level
    @Environment(\.dismiss) private var dismiss
    @State private var tiles: [Tile] = []
    @State private var offset: Double = 0
    @State private var score = 0
    @State private var state: String = "ready"   // ready / playing / failed / finished
    @State private var failPoint: CGPoint? = nil
    @State private var lastTick: Date? = nil
    @State private var started = false

    private let unit: Double = 190   // 每拍高度

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let colW = w / 4
            ZStack {
                Color.white.ignoresSafeArea()
                // 列分隔线
                ForEach(1..<4, id: \.self) { i in
                    Rectangle().fill(Color.gray.opacity(0.25))
                        .frame(width: 1, height: h)
                        .position(x: colW * Double(i), y: h / 2)
                }
                // 黑块
                ForEach(tiles) { tile in
                    let y = h - (tile.top - offset) - tile.height
                    if y > -tile.height && y < h + 50 {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(tile.hit ? Color.gray.opacity(0.45) : Color.black)
                            .frame(width: colW - 4, height: tile.height - 4)
                            .position(x: colW * (Double(tile.column) + 0.5), y: y + tile.height / 2)
                    }
                }
                if let p = failPoint {
                    Rectangle().fill(Color.red.opacity(0.7))
                        .frame(width: colW, height: 160)
                        .position(x: p.x, y: p.y)
                }
                VStack {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").font(.title3.bold())
                        }
                        Spacer()
                        Text(level.name).font(.headline)
                        Spacer()
                        Text("\(score)").font(.title2.bold()).monospacedDigit()
                    }
                    .padding()
                    Spacer()
                    if state == "ready" {
                        Text("点第一个黑块开始").font(.title3.bold())
                            .padding(.bottom, 120)
                    }
                }
                if state == "failed" || state == "finished" {
                    resultOverlay
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                handleTap(location, width: w, height: h)
            }
            .onAppear { setup(height: h) }
            .onReceive(Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()) { now in
                tick(now, height: h)
            }
        }
        .navigationBarHidden(true)
    }

    private var resultOverlay: some View {
        VStack(spacing: 16) {
            Text(state == "finished" ? "🎉 完成！" : "踩到白块了")
                .font(.largeTitle.bold())
            Text("得分 \(score) / \(tiles.count)")
                .font(.title3)
            if state == "finished" {
                Text("⭐⭐⭐").font(.title)
            }
            HStack(spacing: 20) {
                Button("重玩") { restart() }
                    .buttonStyle(.borderedProminent)
                Button("选关") { dismiss() }
                    .buttonStyle(.bordered)
            }
        }
        .padding(32)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
    }

    private func setup(height: Double) {
        var result: [Tile] = []
        var cursor: Double = 0
        var seed = UInt64(level.index &* 2654435761 &+ 97)
        func rand() -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 33) % 4)
        }
        var lastCol = -1
        var repeatCount = 0
        for (i, note) in level.notes.enumerated() {
            let height = max(90, note.beats * unit)
            if note.midi >= 0 {
                var col = rand()
                if col == lastCol {
                    repeatCount += 1
                    if repeatCount >= 2 { col = (col + 1 + rand() % 3) % 4; repeatCount = 0 }
                } else { repeatCount = 0 }
                lastCol = col
                result.append(Tile(id: i, column: col, top: cursor, height: height, midi: note.midi))
            }
            cursor += height
        }
        tiles = result
        offset = -height * 0.55
        score = 0
        state = "ready"
        started = false
        failPoint = nil
        lastTick = nil
    }

    private func restart() {
        // 用当前屏幕高度近似重置
        setup(height: UIScreen.main.bounds.height)
    }

    private func tick(_ now: Date, height: Double) {
        guard state == "playing" else { lastTick = now; return }
        if let last = lastTick {
            offset += level.speed * now.timeIntervalSince(last)
        }
        lastTick = now
        // 漏掉黑块：块底边越过屏幕底部且未点
        for tile in tiles where !tile.hit {
            let bottomFromBottom = tile.top - offset
            if bottomFromBottom < -10 {
                fail(at: nil)
                return
            }
            break
        }
        if tiles.allSatisfy({ $0.hit }) {
            finish()
        }
    }

    private func handleTap(_ location: CGPoint, width: Double, height: Double) {
        guard state == "ready" || state == "playing" else { return }
        let colW = width / 4
        // 找被点中的黑块（最靠下的未点块优先）
        let candidates = tiles.filter { tile in
            !tile.hit &&
            location.x >= colW * Double(tile.column) &&
            location.x < colW * Double(tile.column + 1) &&
            (height - location.y) >= (tile.top - offset) &&
            (height - location.y) < (tile.top - offset + tile.height)
        }
        if let tile = candidates.min(by: { $0.top < $1.top }) {
            if let idx = tiles.firstIndex(where: { $0.id == tile.id }) {
                tiles[idx].hit = true
            }
            score += 1
            PianoSynth.shared.play(midi: tile.midi)
            if state == "ready" { state = "playing"; started = true; lastTick = Date() }
            if tiles.allSatisfy({ $0.hit }) { finish() }
        } else if state == "playing" {
            fail(at: location)
        }
    }

    private func fail(at point: CGPoint?) {
        state = "failed"
        failPoint = point
        let ratio = tiles.isEmpty ? 0 : Double(score) / Double(tiles.count)
        let star = ratio >= 0.7 ? 2 : (ratio >= 0.4 ? 1 : 0)
        Progress.save(level: level.index, score: score, stars: star)
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    private func finish() {
        guard state != "finished" else { return }
        state = "finished"
        Progress.save(level: level.index, score: score, stars: 3)
        if level.index + 2 > Progress.unlocked {
            Progress.unlocked = min(100, level.index + 2)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
