import SwiftUI
import AVFoundation

// MARK: - 合成钢琴音（全容错，失败静音绝不崩溃）
final class PianoSynth {
    static let shared = PianoSynth()
    private var engine: AVAudioEngine?
    private var players: [AVAudioPlayerNode] = []
    private var cache: [Int: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private let sampleRate = 44100.0
    private lazy var format: AVAudioFormat? =
        AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)

    private init() {}

    private func ensureEngine() -> Bool {
        if let engine, engine.isRunning, !players.isEmpty { return true }
        guard let format else { return false }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            let e = engine ?? AVAudioEngine()
            if players.isEmpty {
                for _ in 0..<8 {
                    let p = AVAudioPlayerNode()
                    e.attach(p)
                    // 关键：连接格式必须与 buffer 格式一致（单声道 44.1k），
                    // 否则 scheduleBuffer 会抛 ObjC 异常直接崩溃
                    e.connect(p, to: e.mainMixerNode, format: format)
                    players.append(p)
                }
            }
            if !e.isRunning { try e.start() }
            engine = e
            return true
        } catch {
            return false
        }
    }

    func play(midi: Int) {
        guard midi >= 0, midi < 128, ensureEngine(), !players.isEmpty else { return }
        guard let buffer = cache[midi] ?? makeBuffer(midi: midi) else { return }
        cache[midi] = buffer
        let player = players[nextPlayer % players.count]
        nextPlayer += 1
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
    }

    private func makeBuffer(midi: Int) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let freq = 440.0 * pow(2.0, Double(midi - 69) / 12.0)
        let frames = AVAudioFrameCount(sampleRate * 1.4)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let decay = exp(-3.2 * t)
            var v = sin(2 * Double.pi * freq * t)
            v += 0.45 * sin(2 * Double.pi * freq * 2 * t) * exp(-2.0 * t)
            v += 0.18 * sin(2 * Double.pi * freq * 3 * t) * exp(-3.0 * t)
            v += 0.06 * sin(2 * Double.pi * freq * 4.2 * t) * exp(-5.0 * t)
            channel[i] = Float(v * decay * 0.55)
        }
        return buffer
    }
}

// MARK: - 成绩保存（ObservableObject，选关页自动刷新，无 onAppear 自增循环）
final class ProgressStore: ObservableObject {
    static let shared = ProgressStore()
    @Published private(set) var version = 0
    private init() {}

    func bestScore(_ level: Int) -> Int {
        _ = version
        return UserDefaults.standard.integer(forKey: "best-\(level)")
    }
    func stars(_ level: Int) -> Int {
        _ = version
        return UserDefaults.standard.integer(forKey: "stars-\(level)")
    }
    var unlocked: Int {
        _ = version
        return max(1, UserDefaults.standard.integer(forKey: "unlocked"))
    }
    func save(level: Int, score: Int, stars: Int) {
        if score > bestScore(level) {
            UserDefaults.standard.set(score, forKey: "best-\(level)")
        }
        if stars > self.stars(level) {
            UserDefaults.standard.set(stars, forKey: "stars-\(level)")
        }
        version += 1
    }
    func unlock(upTo level: Int) {
        if level > unlocked {
            UserDefaults.standard.set(min(100, level), forKey: "unlocked")
            version += 1
        }
    }
}

// MARK: - 游戏
struct Tile: Identifiable {
    let id: Int
    let column: Int
    let top: Double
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
    @State private var state: String = "ready"
    @State private var failPoint: CGPoint? = nil
    @State private var lastTick: Date? = nil
    @State private var screenH: Double = 700

    private let unit: Double = 190

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let colW = w / 4
            ZStack {
                LinearGradient(colors: [Color(red: 0.93, green: 0.88, blue: 1.0),
                                        Color(red: 1.0, green: 0.92, blue: 0.96),
                                        Color(red: 0.88, green: 0.96, blue: 1.0)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                // 四列交替底色
                ForEach(0..<4, id: \.self) { i in
                    Rectangle()
                        .fill(i % 2 == 0 ? Color.white.opacity(0.35) : Color.purple.opacity(0.06))
                        .frame(width: colW, height: h)
                        .position(x: colW * (Double(i) + 0.5), y: h / 2)
                }
                ForEach(1..<4, id: \.self) { i in
                    Rectangle().fill(Color.purple.opacity(0.18))
                        .frame(width: 1.5, height: h)
                        .position(x: colW * Double(i), y: h / 2)
                }
                // 黑块：圆角渐变 + 高光 + 阴影
                ForEach(tiles) { tile in
                    let y = h - (tile.top - offset) - tile.height
                    if y > -tile.height && y < h + 50 {
                        tileView(tile: tile, width: colW - 8, height: tile.height - 6)
                            .position(x: colW * (Double(tile.column) + 0.5),
                                      y: y + tile.height / 2)
                    }
                }
                if let p = failPoint {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(LinearGradient(colors: [.red.opacity(0.85), .orange.opacity(0.7)],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(width: colW - 8, height: 150)
                        .position(x: p.x, y: p.y)
                    Text("✕").font(.largeTitle.bold()).foregroundStyle(.white)
                        .position(x: p.x, y: p.y)
                }
                VStack {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left")
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(LinearGradient(colors: [.purple, .pink],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                                            in: Circle())
                                .shadow(color: .purple.opacity(0.4), radius: 5, y: 3)
                        }
                        Spacer()
                        Text(level.name)
                            .font(.headline.bold())
                            .foregroundStyle(.purple)
                        Spacer()
                        Text("\(score)")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(LinearGradient(colors: [.pink, .orange],
                                                            startPoint: .leading, endPoint: .trailing))
                            .monospacedDigit()
                            .frame(minWidth: 52)
                    }
                    .padding(.horizontal)
                    .padding(.top, 6)
                    Spacer()
                    if state == "ready" {
                        Text("👆 点第一个黑块开始")
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22).padding(.vertical, 12)
                            .background(LinearGradient(colors: [.pink, .orange],
                                                       startPoint: .leading, endPoint: .trailing),
                                        in: Capsule())
                            .shadow(color: .pink.opacity(0.5), radius: 10, y: 5)
                            .padding(.bottom, 130)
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
            .onAppear {
                screenH = h
                if tiles.isEmpty { setup(height: h) }
            }
            .onReceive(Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()) { now in
                tick(now)
            }
        }
        .navigationBarHidden(true)
    }

    private func tileView(tile: Tile, width: Double, height: Double) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(tile.hit
                      ? LinearGradient(colors: [.pink, .orange],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                      : LinearGradient(colors: [Color(red: 0.16, green: 0.12, blue: 0.28),
                                                Color(red: 0.05, green: 0.05, blue: 0.12)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            // 顶部高光
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(colors: [.white.opacity(tile.hit ? 0.35 : 0.28), .clear],
                                     startPoint: .top, endPoint: .center))
            if tile.height > 260 {
                Image(systemName: "music.note")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.5))
            }
            if tile.hit {
                Image(systemName: "checkmark")
                    .font(.title3.bold())
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(width: width, height: height)
        .overlay(RoundedRectangle(cornerRadius: 16)
            .stroke(.white.opacity(0.35), lineWidth: 1))
        .shadow(color: (tile.hit ? Color.pink : Color.black).opacity(0.35), radius: 7, y: 4)
        .scaleEffect(tile.hit ? 0.94 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.55), value: tile.hit)
    }

    private var resultOverlay: some View {
        VStack(spacing: 16) {
            Text(state == "finished" ? "🎉 完成啦！" : "💥 踩到白块了")
                .font(.system(size: 32, weight: .heavy, design: .rounded))
                .foregroundStyle(LinearGradient(colors: [.purple, .pink],
                                                startPoint: .leading, endPoint: .trailing))
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { s in
                    Image(systemName: "star.fill")
                        .font(.system(size: 38))
                        .foregroundStyle(s < earnedStars ? Color.yellow : .gray.opacity(0.3))
                        .shadow(color: .orange.opacity(s < earnedStars ? 0.7 : 0), radius: 6)
                }
            }
            Text("得分 \(score) / \(tiles.count)")
                .font(.title3.bold())
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                Button { setup(height: screenH) } label: {
                    Label("重玩", systemImage: "arrow.clockwise")
                        .font(.headline.bold()).foregroundStyle(.white)
                        .padding(.horizontal, 26).padding(.vertical, 13)
                        .background(LinearGradient(colors: [.pink, .orange],
                                                   startPoint: .leading, endPoint: .trailing),
                                    in: Capsule())
                }
                Button { dismiss() } label: {
                    Label("选关", systemImage: "square.grid.2x2")
                        .font(.headline.bold()).foregroundStyle(.purple)
                        .padding(.horizontal, 26).padding(.vertical, 13)
                        .background(.white.opacity(0.85), in: Capsule())
                        .overlay(Capsule().stroke(.purple.opacity(0.35), lineWidth: 1.5))
                }
            }
        }
        .padding(30)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.6), lineWidth: 1.5))
        .shadow(color: .purple.opacity(0.3), radius: 24, y: 10)
        .padding(.horizontal, 28)
    }

    private var earnedStars: Int {
        if state == "finished" { return 3 }
        let ratio = tiles.isEmpty ? 0 : Double(score) / Double(tiles.count)
        return ratio >= 0.7 ? 2 : (ratio >= 0.4 ? 1 : 0)
    }

    private func setup(height: Double) {
        var result: [Tile] = []
        var cursor: Double = 0
        var seed = UInt64(bitPattern: Int64(level.index &* 2654435761 &+ 97))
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
        failPoint = nil
        lastTick = nil
    }

    private func tick(_ now: Date) {
        guard state == "playing" else { lastTick = now; return }
        if let last = lastTick {
            let dt = min(now.timeIntervalSince(last), 0.05)
            offset += level.speed * dt
        }
        lastTick = now
        for tile in tiles where !tile.hit {
            if tile.top - offset < -10 {
                fail(at: nil)
                return
            }
            break
        }
        if !tiles.isEmpty && tiles.allSatisfy({ $0.hit }) {
            finish()
        }
    }

    private func handleTap(_ location: CGPoint, width: Double, height: Double) {
        guard state == "ready" || state == "playing" else { return }
        let colW = width / 4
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
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if state == "ready" { state = "playing"; lastTick = Date() }
            if !tiles.isEmpty && tiles.allSatisfy({ $0.hit }) { finish() }
        } else if state == "playing" {
            fail(at: location)
        }
    }

    private func fail(at point: CGPoint?) {
        guard state == "playing" else { return }
        state = "failed"
        failPoint = point
        ProgressStore.shared.save(level: level.index, score: score, stars: earnedStars)
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    private func finish() {
        guard state != "finished" else { return }
        state = "finished"
        ProgressStore.shared.save(level: level.index, score: score, stars: 3)
        ProgressStore.shared.unlock(upTo: level.index + 2)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
