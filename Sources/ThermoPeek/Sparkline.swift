import SwiftUI
import ThermoPeekCore

/// Ten minutes of CPU temperature. The vertical scale is fixed, so a high line always means a hot
/// Mac and small wobbles never look dramatic.
struct Sparkline: View {
    let points: [History.Point]
    let window: TimeInterval
    let color: Color

    private static let scale = 30.0...100.0
    /// A longer silence means the Mac was asleep: leave a gap instead of inventing a line.
    private static let longestStep: TimeInterval = 30
    private static let inset: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            let floor = size.height - 0.5
            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: floor))
            baseline.addLine(to: CGPoint(x: size.width, y: floor))
            context.stroke(baseline, with: .color(.primary.opacity(0.15)), lineWidth: 1)

            guard let end = points.last?.date else { return }
            for run in runs {
                let places = run.map { place($0, end: end, in: size) }
                guard let first = places.first, let last = places.last else { continue }
                var line = Path()
                line.addLines(places)
                var area = line
                area.addLine(to: CGPoint(x: last.x, y: floor))
                area.addLine(to: CGPoint(x: first.x, y: floor))
                area.closeSubpath()
                context.fill(area, with: .color(color.opacity(0.14)))
                context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            if let last = points.last {
                let centre = place(last, end: end, in: size)
                context.fill(Path(ellipseIn: CGRect(x: centre.x - 4, y: centre.y - 4, width: 8, height: 8)), with: .color(color))
            }
        }
    }

    private var runs: [[History.Point]] {
        points.reduce(into: []) { runs, point in
            if let previous = runs.last?.last, point.date.timeIntervalSince(previous.date) <= Self.longestStep {
                runs[runs.count - 1].append(point)
            } else {
                runs.append([point])
            }
        }
    }

    private func place(_ point: History.Point, end: Date, in size: CGSize) -> CGPoint {
        let age = end.timeIntervalSince(point.date) / window
        let range = Self.scale
        let height = (min(max(point.value, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
        return CGPoint(
            x: (size.width - Self.inset) * (1 - age),
            y: Self.inset + (size.height - 1 - Self.inset) * (1 - height))
    }
}
