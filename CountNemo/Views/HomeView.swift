import SwiftUI

struct HomeView: View {
    @AppStorage("level") private var level: Level = .normal
    @State private var showRules = false
    /// 게임에서 돌아오면 기록을 다시 읽는다
    @State private var statsTick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.paper.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 0) {
                    wordmark
                        .padding(.top, 48)

                    Spacer()

                    menu

                    Spacer()

                    Text("문제마다 5분 · 빈칸은 0 · 크기가 다르면 다른 네모")
                        .font(.caption)
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.bottom, 20)
                }
                .padding(.horizontal, 28)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRules) { RulesView() }
            .onAppear { statsTick += 1 }
        }
        .tint(Theme.ink)
    }

    // MARK: - 워드마크

    private var wordmark: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 미니 그림: 숫자 네 칸과, 그중 두 칸을 묶은 네모
            HStack(spacing: 0) {
                ForEach([3, 4, 0, 2], id: \.self) { number in
                    Text(verbatim: number > 0 ? "\(number)" : "")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 30, height: 30)
                        .background(Theme.board)
                        .overlay(Rectangle().strokeBorder(Theme.gridLine, lineWidth: 0.5))
                }
            }
            .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 1.5))
            .overlay(alignment: .leading) {
                Rectangle().strokeBorder(Theme.accent, lineWidth: 3).frame(width: 60)
            }
            .accessibilityHidden(true)

            Text("네모 몇 개")
                .font(.system(size: 44, weight: .black, design: .serif))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text("합이 타깃 넘버가 되는 네모를 모두 세어 보세요")
                .font(.system(.body, design: .serif))
                .italic()
                .foregroundStyle(Theme.inkSoft)
        }
    }

    // MARK: - 메뉴

    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                showRules = true
            } label: {
                rowLabel(title: "규칙 보기", detail: "한 장으로 끝나는 규칙")
            }
            NavigationLink {
                SoloScreen(level: level)
            } label: {
                rowLabel(title: "혼자 풀기", detail: "5분 안에, 답은 한 번만")
            }

            HStack {
                LevelPicker(level: $level)
                Spacer()
                record
            }
            .padding(.top, 2)
            .padding(.bottom, 18)

            NavigationLink {
                OnlineScreen()
            } label: {
                rowLabel(title: "온라인 대전", detail: "방코드로 친구와 버저 대결")
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }

    private var record: some View {
        let stats = Stats.record(for: level)
        return Text("\(stats.solved) / \(stats.played) 정답 · 최고 연속 \(stats.bestStreak)")
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.inkSoft)
            .id(statsTick)
            .accessibilityIdentifier("record")
    }

    private func rowLabel(title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.hairline).frame(height: 1)
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 24, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
    }
}
