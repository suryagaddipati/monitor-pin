import AppKit

/// Names are based on desktop coordinates, which increase upward in AppKit.
func layoutPositions(_ frames: [NSRect]) -> [String] {
    guard frames.count > 1 else { return frames.map { _ in "" } }
    let xs = frames.map(\.midX)
    let ys = frames.map(\.midY)
    let horizontal = xs.max()! - xs.min()! >= ys.max()! - ys.min()!
    let ordered = frames.indices.sorted {
        if horizontal && xs[$0] != xs[$1] { return xs[$0] < xs[$1] }
        if ys[$0] != ys[$1] { return ys[$0] > ys[$1] }
        return xs[$0] < xs[$1]
    }
    var names = Array(repeating: "", count: frames.count)
    for (rank, index) in ordered.enumerated() {
        switch rank {
        case 0: names[index] = horizontal ? "Left" : "Top"
        case ordered.count - 1: names[index] = horizontal ? "Right" : "Bottom"
        default: names[index] = ordered.count == 3 ? "Center" : "Position \(rank + 1)"
        }
    }
    return names
}
