import SwiftUI

/// 문제 판: 숫자가 적힌 정사각형 칸들.
/// 손가락으로 끌면 시작 칸과 끝 칸을 두 꼭짓점으로 하는 네모가 만들어진다.
struct PuzzleBoardView: View {
    let puzzle: Puzzle
    /// 지금까지 찾은 네모 (옅게 겹쳐 그린다)
    var found: [Rect] = []
    /// 정답 공개 때 강조할 네모
    var highlight: Rect? = nil
    /// 방금 만든 네모의 효과
    var effect = BoardEffect()
    /// 끌고 있는 네모. 끄는 동안 계속 바뀐다
    var selection: Binding<Rect?>? = nil
    /// 손을 떼어 네모 하나를 만들었다. nil이면 판을 끌 수 없다
    var onMake: ((Rect) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let cell = min(geo.size.width / CGFloat(puzzle.cols), geo.size.height / CGFloat(puzzle.rows))
            let width = cell * CGFloat(puzzle.cols)
            let height = cell * CGFloat(puzzle.rows)

            ZStack(alignment: .topLeading) {
                Rectangle().fill(Theme.board)

                ForEach(found, id: \.self) { rect in
                    Rectangle()
                        .fill(Theme.accent.opacity(0.07))
                        .overlay(Rectangle().strokeBorder(Theme.accent.opacity(0.55), lineWidth: 2))
                        .padding(3)
                        .frame(width: cell * CGFloat(rect.width), height: cell * CGFloat(rect.height))
                        .offset(x: cell * CGFloat(rect.left), y: cell * CGFloat(rect.top))
                }

                if let highlight {
                    Rectangle()
                        .fill(Theme.accent.opacity(0.18))
                        .frame(width: cell * CGFloat(highlight.width), height: cell * CGFloat(highlight.height))
                        .offset(x: cell * CGFloat(highlight.left), y: cell * CGFloat(highlight.top))
                }

                ForEach(0..<puzzle.cells.count, id: \.self) { index in
                    let number = puzzle.cells[index]
                    if number > 0 {
                        Text(verbatim: "\(number)")
                            .font(.system(size: cell * 0.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                            .frame(width: cell, height: cell)
                            .offset(x: cell * CGFloat(index % puzzle.cols), y: cell * CGFloat(index / puzzle.cols))
                    }
                }

                Path { path in
                    for row in 1..<puzzle.rows {
                        path.move(to: CGPoint(x: 0, y: cell * CGFloat(row)))
                        path.addLine(to: CGPoint(x: width, y: cell * CGFloat(row)))
                    }
                    for col in 1..<puzzle.cols {
                        path.move(to: CGPoint(x: cell * CGFloat(col), y: 0))
                        path.addLine(to: CGPoint(x: cell * CGFloat(col), y: height))
                    }
                }
                .stroke(Theme.gridLine, lineWidth: 1)

                Rectangle().strokeBorder(Theme.ink, lineWidth: 2)

                if let highlight {
                    Rectangle()
                        .strokeBorder(Theme.accent, lineWidth: 4)
                        .frame(width: cell * CGFloat(highlight.width), height: cell * CGFloat(highlight.height))
                        .offset(x: cell * CGFloat(highlight.left), y: cell * CGFloat(highlight.top))
                }

                if let flash = effect.flash {
                    Rectangle()
                        .fill(Theme.accent.opacity(0.28))
                        .overlay(Rectangle().strokeBorder(Theme.accent, lineWidth: 4))
                        .frame(width: cell * CGFloat(flash.width), height: cell * CGFloat(flash.height))
                        .offset(x: cell * CGFloat(flash.left), y: cell * CGFloat(flash.top))
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }

                if let miss = effect.miss {
                    Rectangle()
                        .strokeBorder(Theme.inkSoft, style: StrokeStyle(lineWidth: 3, dash: [7, 5]))
                        .frame(width: cell * CGFloat(miss.width), height: cell * CGFloat(miss.height))
                        .offset(x: cell * CGFloat(miss.left), y: cell * CGFloat(miss.top))
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }

                if let dragging = selection?.wrappedValue {
                    Rectangle()
                        .fill(Theme.ink.opacity(0.08))
                        .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 3))
                        .frame(width: cell * CGFloat(dragging.width), height: cell * CGFloat(dragging.height))
                        .offset(x: cell * CGFloat(dragging.left), y: cell * CGFloat(dragging.top))
                }
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .gesture(drag(cell: cell), including: onMake == nil ? .none : .all)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(CGFloat(puzzle.cols) / CGFloat(puzzle.rows), contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("board")
        .accessibilityLabel(Text("문제 판"))
        .accessibilityValue(Text(verbatim: spokenCells))
    }

    private func drag(cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                selection?.wrappedValue = rect(from: value.startLocation, to: value.location, cell: cell)
            }
            .onEnded { value in
                selection?.wrappedValue = nil
                onMake?(rect(from: value.startLocation, to: value.location, cell: cell))
            }
    }

    private func rect(from start: CGPoint, to end: CGPoint, cell: CGFloat) -> Rect {
        Rect(from: position(start, cell: cell), to: position(end, cell: cell))
    }

    /// 손가락 위치의 칸. 판 밖으로 나가면 가장자리 칸으로 본다
    private func position(_ point: CGPoint, cell: CGFloat) -> (row: Int, col: Int) {
        (row: min(max(Int(point.y / cell), 0), puzzle.rows - 1),
         col: min(max(Int(point.x / cell), 0), puzzle.cols - 1))
    }

    /// 줄마다 숫자를 읽는다. 빈칸은 0
    private var spokenCells: String {
        (0..<puzzle.rows).map { row in
            (0..<puzzle.cols).map { String(puzzle.number(row: row, col: $0)) }.joined(separator: " ")
        }.joined(separator: ", ")
    }
}
