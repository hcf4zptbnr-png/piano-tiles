import SwiftUI

@main
struct PianoTilesApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @ObservedObject private var progress = ProgressStore.shared

    private let palettes: [[Color]] = [
        [.pink, .orange], [.purple, .pink], [.blue, .cyan],
        [.green, .teal], [.orange, .yellow], [.indigo, .purple],
        [.red, .pink], [.teal, .green]
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [Color(red: 0.98, green: 0.85, blue: 0.95),
                                        Color(red: 0.82, green: 0.88, blue: 1.0),
                                        Color(red: 0.85, green: 0.98, blue: 0.92)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                // 装饰音符
                ForEach(0..<10, id: \.self) { i in
                    Image(systemName: i % 2 == 0 ? "music.note" : "music.quarternote.3")
                        .font(.system(size: CGFloat(18 + (i * 7) % 26)))
                        .foregroundStyle(.white.opacity(0.35))
                        .position(x: CGFloat(30 + (i * 67) % 340),
                                  y: CGFloat(60 + (i * 113) % 700))
                }
                ScrollView {
                    VStack(spacing: 4) {
                        Text("🎹 别踩白块")
                            .font(.system(size: 40, weight: .heavy, design: .rounded))
                            .foregroundStyle(LinearGradient(colors: [.purple, .pink, .orange],
                                                            startPoint: .leading, endPoint: .trailing))
                            .shadow(color: .white.opacity(0.8), radius: 2, y: 2)
                        Text("点黑块 · 别点白块 · 100 关经典旋律")
                            .font(.subheadline.bold())
                            .foregroundStyle(.purple.opacity(0.7))
                    }
                    .padding(.top, 18)
                    .padding(.bottom, 10)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(Songs.levels) { level in
                            let locked = level.index >= progress.unlocked
                            let colors = palettes[level.index % palettes.count]
                            NavigationLink {
                                GameView(level: level)
                            } label: {
                                VStack(alignment: .leading, spacing: 7) {
                                    HStack {
                                        Text("第 \(level.index + 1) 关")
                                            .font(.caption.bold())
                                            .padding(.horizontal, 8).padding(.vertical, 3)
                                            .background(.white.opacity(0.35), in: Capsule())
                                        Spacer()
                                        if locked {
                                            Image(systemName: "lock.fill")
                                        } else {
                                            HStack(spacing: 1) {
                                                ForEach(0..<3, id: \.self) { s in
                                                    Image(systemName: "star.fill")
                                                        .font(.caption2)
                                                        .foregroundStyle(s < progress.stars(level.index)
                                                                         ? Color.yellow : .white.opacity(0.45))
                                                        .shadow(color: .orange.opacity(0.6), radius: 1)
                                                }
                                            }
                                        }
                                    }
                                    Text(level.name)
                                        .font(.title3.bold())
                                        .lineLimit(1)
                                    Text(locked ? "完成上一关解锁 🔒"
                                                : "最高分 \(progress.bestScore(level.index))")
                                        .font(.caption)
                                        .opacity(0.9)
                                }
                                .foregroundStyle(.white)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    LinearGradient(colors: locked ? [.gray.opacity(0.55), .gray.opacity(0.4)] : colors,
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 20))
                                .overlay(RoundedRectangle(cornerRadius: 20)
                                    .stroke(.white.opacity(0.55), lineWidth: 1.5))
                                .shadow(color: (locked ? Color.gray : colors[0]).opacity(0.45),
                                        radius: 8, y: 4)
                            }
                            .disabled(locked)
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .navigationBarHidden(true)
        }
    }
}
