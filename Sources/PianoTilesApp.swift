import SwiftUI

@main
struct PianoTilesApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var refresh = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("别踩白块").font(.largeTitle.bold())
                    Text("点黑块，别点白块 · 100 关经典旋律")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(Songs.levels) { level in
                        let locked = level.index >= Progress.unlocked
                        NavigationLink {
                            GameView(level: level)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("\(level.index + 1)")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if locked {
                                        Image(systemName: "lock.fill")
                                            .foregroundStyle(.secondary)
                                    } else {
                                        Text(String(repeating: "⭐", count: Progress.stars(level.index)))
                                            .font(.caption)
                                    }
                                }
                                Text(level.name)
                                    .font(.headline)
                                    .foregroundStyle(locked ? .secondary : .primary)
                                    .lineLimit(1)
                                Text(locked ? "完成上一关解锁" : "最高分 \(Progress.bestScore(level.index))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.black.opacity(locked ? 0.04 : 0.08),
                                        in: RoundedRectangle(cornerRadius: 16))
                        }
                        .disabled(locked)
                    }
                }
                .padding(.horizontal)
                .id(refresh)
            }
            .navigationBarHidden(true)
            .onAppear { refresh += 1 }
        }
    }
}
