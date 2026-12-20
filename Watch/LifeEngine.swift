import Foundation

/// Binary outer-totalistic automata with wraparound boundaries.
enum WristRule: String, CaseIterable, Identifiable {
    case life = "B3/S23"
    case highLife = "B36/S23"
    var id: String { rawValue }
    var name: String { self == .life ? "Conway" : "HighLife" }
    func next(alive: Bool, neighbors: Int) -> Bool {
        alive ? (neighbors == 2 || neighbors == 3) :
        (neighbors == 3 || (self == .highLife && neighbors == 6))
    }
}

struct WristRepeat: Equatable {
    let period: Int
    let dx: Int
    let dy: Int
}
struct WristLife {
    let width: Int, height: Int
    var cells: [UInt8]
    var generation = 0
    var rule: WristRule = .life { didSet { resetTracking() } }
    var tracking = false { didSet { resetTracking() } }
    private var history: [[UInt8]] = []
    private(set) var lastRepeat: WristRepeat?
    private mutating func resetTracking() {
        history.removeAll(keepingCapacity: true)
        lastRepeat = nil
    }
    private mutating func classifyRepeat() {
        let offsets = [(0,0),(-1,0),(0,-1),(0,1),(1,0),(-1,-1),(-1,1),(1,-1),(1,1)]
        lastRepeat = nil
        for (i, old) in history.reversed().enumerated() {
            guard old.reduce(0, { $0 + Int($1) }) == population else { continue }
            for (dx,dy) in offsets {
                let match = cells.indices.allSatisfy { j in
                    cells[j] == old[index(j % width - dx, j / width - dy)]
                }
                if match { lastRepeat = WristRepeat(period: i+1, dx: dx, dy: dy); break }
            }
            if lastRepeat != nil { break }
        }
        history.append(cells)
        if history.count > 4 { history.removeFirst() }
    }
    init(width: Int = 24, height: Int = 16) {
        precondition(width >= 3 && height >= 3)
        self.width = width; self.height = height
        cells = Array(repeating: 0, count: width * height)
    }
    var population: Int { cells.reduce(0) { $0 + Int($1) } }
    func index(_ x: Int, _ y: Int) -> Int {
        ((y % height + height) % height) * width + ((x % width + width) % width)
    }
    mutating func step() {
        if tracking && history.isEmpty { history.append(cells) }
        var next = cells
        for y in 0..<height {
            for x in 0..<width {
                var n = 0
                for dy in -1...1 {
                    for dx in -1...1 where dx != 0 || dy != 0 {
                        n += Int(cells[index(x + dx, y + dy)])
                    }
                }
                let i = index(x,y)
                next[i] = rule.next(alive: cells[i] != 0, neighbors: n) ? 1 : 0
            }
        }
        cells = next; generation += 1
        if tracking { classifyRepeat() }
    }
    mutating func toggle(x: Int, y: Int) {
        let i = index(x, y); cells[i] = 1 - cells[i]; resetTracking()
    }
    mutating func seed(_ pattern: WristPattern) {
        cells = Array(repeating: 0, count: cells.count); generation = 0; resetTracking()
        if pattern == .random {
            cells = cells.map { _ in UInt8.random(in: 0...3) == 0 ? 1 : 0 }
            return
        }
        for (dx, dy) in pattern.points {
            cells[index(width / 2 + dx, height / 2 + dy)] = 1
        }
    }
}

enum WristPattern: String, CaseIterable, Identifiable {
    case glider = "Glider", blinker = "Blinker", pulsar = "Pulsar", block = "Block", random = "Random", clear = "Clear"
    var id: String { rawValue }
    var points: [(Int, Int)] {
        switch self {
        case .glider: return [(0,-1),(1,0),(-1,1),(0,1),(1,1)]
        case .blinker: return [(-1,0),(0,0),(1,0)]
        case .block: return [(0,0),(1,0),(0,1),(1,1)]
        case .pulsar:
            var points: [(Int, Int)] = []
            for a in [-6,-1,1,6] {
                for b in [-4,-3,-2,2,3,4] { points += [(a,b),(b,a)] }
            }
            return points
        case .random, .clear: return []
        }
    }
}
