import SwiftUI

struct HomeView: View {
    @AppStorage("level") private var level: Level = .normal
    @State private var showRules = false
    /// 게임에서 돌아오면 기록을 다시 읽는다
    @State private var statsTick = 0
    @ObservedObject private var store = Store.shared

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
                        .padding(.bottom, 10)

                    removeAds
                        .padding(.bottom, 14)
                }
                .padding(.horizontal, 28)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { BannerAd() }
            .alert(noticeText, isPresented: Binding(get: { store.notice != nil },
                                                    set: { if !$0 { store.notice = nil } })) {
                Button("확인", role: .cancel) {}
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

            Text("네모 만들기")
                .font(.system(size: 44, weight: .black, design: .serif))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text("합이 타깃 넘버가 되는 네모를 모두 만들어 보세요")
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
            daily

            NavigationLink {
                SoloScreen(level: level)
            } label: {
                rowLabel(title: "혼자 풀기", detail: "다 만들었으면 없음")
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
                rowLabel(title: "온라인 대전", detail: "방코드로 친구와 빨리 만들기")
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }

    /// 오늘의 문제. 풀었으면 결과를 보여 주고 다시 열 수 없다
    @ViewBuilder
    private var daily: some View {
        let today = Daily.key()
        let streak = Daily.streak(today: today)
        if let result = Daily.result(for: today) {
            Group {
                if result.solved {
                    rowLabel(title: "오늘의 문제",
                             detail: "완료 · \(clockText(result.seconds)) · 연속 \(streak)일", chevron: false)
                } else {
                    rowLabel(title: "오늘의 문제", detail: "내일 다시 도전", chevron: false)
                }
            }
            .id(statsTick)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("daily-done")
        } else {
            NavigationLink {
                SoloScreen(level: Daily.level, daily: today)
            } label: {
                rowLabel(title: "오늘의 문제", detail: "모두에게 같은 한 문제 · 연속 \(streak)일")
            }
            .id(statsTick)
            .accessibilityIdentifier("daily")
        }
    }

    private var record: some View {
        let stats = Stats.record(for: level)
        let best = Stats.bestTime(for: level).map(clockText) ?? "-"
        return Text("\(stats.solved) / \(stats.played) 정답 · 최고 연속 \(stats.bestStreak) · 최단 \(best)")
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.inkSoft)
            .id(statsTick)
            .accessibilityIdentifier("record")
    }

    // MARK: - 광고 제거

    @ViewBuilder
    private var removeAds: some View {
        if store.adsRemoved {
            Text("광고 제거됨")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.inkSoft)
                .accessibilityIdentifier("ads-removed")
        } else {
            HStack(spacing: 18) {
                Button {
                    Task { await store.purchase() }
                } label: {
                    HStack(spacing: 4) {
                        Text("광고 제거").underline()
                        if let price = store.price {
                            Text(verbatim: "· \(price)")
                        }
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.ink)
                }
                .accessibilityIdentifier("remove-ads")

                Button {
                    Task { await store.restore() }
                } label: {
                    Text("구매 복원")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSoft)
                        .underline()
                }
                .accessibilityIdentifier("restore")

                if store.isBusy {
                    ProgressView().controlSize(.small)
                }
            }
            .disabled(store.isBusy)
        }
    }

    private var noticeText: LocalizedStringKey {
        switch store.notice {
        case .purchased: return "광고를 제거했습니다. 고맙습니다!"
        case .restored: return "구매를 복원했습니다"
        case .nothingToRestore: return "복원할 구매가 없습니다"
        case .unavailable: return "지금은 상품 정보를 불러올 수 없습니다. 잠시 뒤에 다시 시도해 주세요"
        case .pending: return "승인을 기다리는 중입니다. 승인되면 광고가 사라집니다"
        case .failed, .none: return "결제를 마치지 못했습니다"
        }
    }

    private func rowLabel(title: LocalizedStringKey, detail: LocalizedStringKey, chevron: Bool = true) -> some View {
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
                Image(systemName: chevron ? "chevron.right" : "checkmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
    }
}
