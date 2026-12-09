import SwiftUI

/// 문제 판: 숫자가 적힌 정사각형 칸들. 정답 공개 때는 네모 하나를 주홍 테두리로 보여 준다.
struct PuzzleBoardView: View {
    let puzzle: Puzzle
    var highlight: Rect? = nil

    var body: some View {
        GeometryReader { geo in
            let cell = min(geo.size.width / CGFloat(puzzle.cols), geo.size.height / CGFloat(puzzle.rows))
            let width = cell * CGFloat(puzzle.cols)
            let height = cell * CGFloat(puzzle.rows)

            ZStack(alignment: .topLeading) {
                Rectangle().fill(Theme.board)

                if let highlight {
                    Rectangle()
                        .fill(Theme.accent.opacity(0.16))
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
            }
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(CGFloat(puzzle.cols) / CGFloat(puzzle.rows), contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("board")
        .accessibilityLabel(Text("문제 판"))
        .accessibilityValue(Text(verbatim: spokenCells))
    }

    /// 줄마다 숫자를 읽는다. 빈칸은 0
    private var spokenCells: String {
        (0..<puzzle.rows).map { row in
            (0..<puzzle.cols).map { String(puzzle.number(row: row, col: $0)) }.joined(separator: " ")
        }.joined(separator: ", ")
    }
}
