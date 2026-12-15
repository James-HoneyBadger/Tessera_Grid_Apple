// Appended to the Swift model by Tests/check.sh. No mocks or UI frameworks substituted.
@main struct Audit {
    static func main() throws {
        let reverse = CommandLine.arguments.contains("--reverse")
        let modes = reverse ? Array(Model.allCases.reversed()) : Model.allCases
        let sim = Simulation()
        // The host harness redirects app storage into a disposable directory.
        precondition(ProcessInfo.processInfo.environment["TG_TEST_STORAGE"] != nil)
        for model in modes {
            let source = Simulation()
            source.select(model)
            if model == .elementary { source.elementaryRule(30) }
            if model == .custom { source.customRules(72, 12) }
            for _ in 0..<13 { source.step() }
            try source.save(rule: "B36/S23", wolfram: 30, speed: 0.45)
            let restored = Simulation()
            restored.select(model)
            let record = try restored.restore()
            precondition(record.speed == 0.45 && record.rule == "B36/S23" && record.wolfram == 30)
            for _ in 0..<50 {
                precondition(source.generation == restored.generation && source.marker == restored.marker)
                precondition(source.cells == restored.cells)
                source.step()
                restored.step()
            }
            let cells = restored.cells
            try Data("invalid".utf8).write(to: restored.checkpointURL)
            do {
                _ = try restored.restore()
                fatalError("Accepted a damaged experiment")
            } catch {
                precondition(restored.cells == cells && restored.generation == 63)
            }
        }
        var switches = 0
        for source in modes {
            for target in modes where source != target {
                sim.select(source)
                sim.random()
                for _ in 0..<5 { sim.step() }
                sim.select(target)
                precondition(sim.generation == 0 && sim.model == target)
                precondition(!sim.patterns.isEmpty && sim.cells.count == 1296)
                for idx in sim.patterns.indices {
                    sim.seed(idx)
                    precondition(sim.generation == 0)
                    sim.step()
                    precondition(sim.generation == 1)
                    precondition(sim.cells.allSatisfy { $0 <= sim.maxState })
                }
                sim.clear()
                precondition(sim.population == 0)
                for brush in 1...sim.maxState {
                    for pos in [0, 35, 1260, 1295, 666] {
                        sim.paint(pos, brush)
                        precondition(sim.cells[pos] == brush)
                        _ = target.color(brush)
                        sim.paint(pos, 0)
                    }
                }
                sim.select(target)
                precondition(sim.population == 0)
                switches += 1
            }
        }
        precondition(switches == 110)
        let digits=(0..<512).map { mask in
            (0...8).filter { mask & (1 << $0) != 0 }.map {String($0)}.joined()
        }
        for i in 0..<262144 {
            let n = reverse ? 262143-i : i
            let b=n & 511, s=n>>9
            guard let (birth,survival)=ruleMasks("B"+digits[b]+"/S"+digits[s]) else { fatalError() }
            precondition(Int(birth)==b && Int(survival)==s)
        }
        for bad in ["", "/", "B", "B3/S9", "B3//S2", "B-/S", "B3/S23/", "B²/S₃", "B٣/S", "🦡", String(repeating:"9",count:100000)] {
            precondition(ruleMasks(bad) == nil)
        }
        precondition(ruleMasks("b3/s23")?.0 == 8)
        print("PASS 110 model switches, all pattern menus, 262144 rule strings, invalid inputs")
    }
}
