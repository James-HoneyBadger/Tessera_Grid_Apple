import SwiftUI

@main struct TesseraWatchApp: App {
    var body: some Scene { WindowGroup { NavigationStack { WristView() } } }
}

struct WristView: View {
    @Environment(\.scenePhase) private var phase
    @State private var engine: WristLife = {
        var e = WristLife(); e.seed(.pulsar); return e
    }()
    @State private var running = false
    @State private var speed = 3.0
    @State private var showOptions = false
    private let ink = Color(red: 0.55, green: 0.95, blue: 0.67)
    private var interval: Double { 1.0 / speed }
    private var tickID: String { "\(running)-\(speed)-\(phase == .active)" }

    var body: some View {
        ScrollView {
            VStack(spacing: 5) {
                HStack {
                    Text("GEN \(engine.generation)")
                    Spacer()
                    Text("POP \(engine.population)")
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(ink)
                GeometryReader { proxy in
                    Canvas { context, size in
                        let dx = size.width / CGFloat(engine.width)
                        let dy = size.height / CGFloat(engine.height)
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.07)))
                        for y in 0..<engine.height {
                            for x in 0..<engine.width {
                                let rect = CGRect(x: CGFloat(x)*dx + 0.5, y: CGFloat(y)*dy + 0.5, width: max(0,dx-1), height: max(0,dy-1))
                                context.fill(Path(rect), with: .color(engine.cells[y*engine.width+x] == 1 ? ink : Color(white: 0.14)))
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { v in
                        guard !running, proxy.size.width > 0, proxy.size.height > 0 else { return }
                        let x = Int(v.location.x * CGFloat(engine.width) / proxy.size.width)
                        let y = Int(v.location.y * CGFloat(engine.height) / proxy.size.height)
                        guard (0..<engine.width).contains(x), (0..<engine.height).contains(y) else { return }
                        engine.toggle(x: x, y: y)
                    })
                    .accessibilityLabel("Twenty-four by sixteen cellular automaton. \(engine.population) live cells. Generation \(engine.generation).")
                    .accessibilityHint(running ? "Pause before editing." : "Tap to toggle a cell.")
                }
                .aspectRatio(1.5, contentMode: .fit)
                .frame(maxWidth: 162)
                HStack(spacing: 6) {
                    Button {
                        running.toggle()
                    } label: {
                        Image(systemName: running ? "pause.fill" : "play.fill").frame(maxWidth: .infinity)
                    }
                    .tint(ink)
                    .accessibilityLabel(running ? "Pause" : "Run")
                    Button {
                        running = false; engine.step()
                    } label: {
                        Image(systemName: "forward.end.fill").frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel("Step one generation")
                    Button {
                        running = false; showOptions = true
                    } label: {
                        Image(systemName: "slider.horizontal.3").frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel("Patterns and rules")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                HStack {
                    Text(engine.rule.name)
                    Spacer()
                    Text("\(Int(speed)) gen/s")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                if let cycle = engine.lastRepeat {
                    Text("P\(cycle.period) • Δ \(cycle.dx),\(cycle.dy)").font(.caption2).foregroundStyle(ink)
                        .accessibilityLabel("Repeat period \(cycle.period), shift \(cycle.dx), \(cycle.dy)")
                }
                HStack {
                    Button { speed = max(1,speed-1) } label: { Image(systemName:"minus") }
                    .accessibilityLabel("Slower")
                    Spacer()
                    Text("Speed").font(.caption2)
                    Spacer()
                    Button { speed = min(8,speed+1) } label: { Image(systemName:"plus") }
                    .accessibilityLabel("Faster")
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 2)
        }
        .navigationTitle("TesseraGrid")
        .focusable()
        .digitalCrownRotation($speed, from: 1, through: 8, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        .sheet(isPresented: $showOptions) {
            NavigationStack {
                List {
                    Section("Rule") {
                        ForEach(WristRule.allCases) { rule in
                            Button {
                                engine.rule = rule; engine.generation = 0
                            } label: {
                                HStack { Text(rule.name); Spacer(); if engine.rule == rule { Image(systemName: "checkmark") } }
                            }
                        }
                    }
                    Section("Cycle detection") {
                        Toggle("Stop on repeat", isOn: $engine.tracking)
                        Text("Last 4 generations; shifts up to one cell per axis.").font(.caption2)
                    }
                    Section("Load pattern") {
                        ForEach(WristPattern.allCases) { p in
                            Button(p.rawValue) { engine.seed(p); showOptions = false }
                        }
                    }
                }
                .navigationTitle("Lab")
            }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase != .active { running = false }
        }
        .task(id: tickID) {
            guard running, phase == .active else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(interval)) } catch { return }
                guard !Task.isCancelled, running, phase == .active else { return }
                engine.step()
                if engine.tracking && engine.lastRepeat != nil { running = false; return }
            }
        }
    }
}
