import Foundation
struct Fixtures: Decodable { let cases: [Vector] }
struct Vector: Decodable {
    let name: String, rule: String, boundary: String
    let width: Int, height: Int, frames: [String]
}
@main struct ReferenceCheck {
    static func main() throws {
        let file = CommandLine.arguments[1]
        let fixtures = try JSONDecoder().decode(Fixtures.self, from: Data(contentsOf: URL(fileURLWithPath: file)))
        var count = 0, cases = 0
        for v in fixtures.cases where v.boundary == "wrap" {
            guard let rule = WristRule(rawValue: v.rule) else { continue }
            var e = WristLife(width: v.width, height: v.height)
            e.rule = rule
            e.cells = Array(Data(base64Encoded: v.frames[0])!)
            for (i, frame) in v.frames.enumerated() {
                precondition(e.cells == Array(Data(base64Encoded: frame)!), "\(v.name) generation \(i) differs")
                precondition(e.generation == i)
                count += 1
                if i + 1 < v.frames.count { e.step() }
            }
            print("PASS \(v.name): \(v.frames.count) frames")
            cases += 1
        }
        precondition(cases == 5)
        var e = WristLife(); e.seed(.pulsar); precondition(e.population == 48)
        let initial = e.cells
        for _ in 0..<3 { e.step() }
        precondition(e.cells == initial)
        e.seed(.clear); precondition(e.population == 0 && e.generation == 0)
        e.toggle(x:0,y:0); precondition(e.population == 1); e.step(); precondition(e.population == 0)
        e.tracking = true
        e.seed(.glider)
        for _ in 0..<3 { e.step(); precondition(e.lastRepeat == nil) }
        e.step(); precondition(e.lastRepeat == WristRepeat(period: 4, dx: 1, dy: 1))
        e.seed(.blinker); e.step(); precondition(e.lastRepeat == nil)
        e.step(); precondition(e.lastRepeat == WristRepeat(period: 2, dx: 0, dy: 0))
        e.seed(.block); e.step(); precondition(e.lastRepeat == WristRepeat(period: 1, dx: 0, dy: 0))
        e.toggle(x: 0, y: 0); precondition(e.lastRepeat == nil)
        e.seed(.glider); e.step(); e.rule = .highLife; precondition(e.lastRepeat == nil)
        print("PASS bounded Watch repeat detector, still life, blinker, glider and reset")
        print("PASS \(cases) Golly cases, \(count) exact frames; Watch presets and editing")
    }
}
