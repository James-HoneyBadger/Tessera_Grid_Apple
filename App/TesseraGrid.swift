import SwiftUI

@_silgen_name("tg_save") private func tgSave(_ handle: OpaquePointer, _ buffer: UnsafeMutablePointer<UInt8>, _ size: Int) -> Int
@_silgen_name("tg_load") private func tgLoad(_ handle: OpaquePointer, _ buffer: UnsafePointer<UInt8>, _ size: Int) -> Bool

private struct Checkpoint: Codable {
    let model, generation, wolfram: Int
    let rule: String
    let speed: Double
    let bytes: Data
}


@_silgen_name("tg_create") private func tgCreate(_ mode: Int, _ width: Int, _ height: Int) -> OpaquePointer?
@_silgen_name("tg_destroy") private func tgDestroy(_ session: OpaquePointer)
@_silgen_name("tg_advance") private func tgAdvance(_ session: OpaquePointer)
@_silgen_name("tg_reset") private func tgReset(_ session: OpaquePointer)
@_silgen_name("tg_copy") private func tgCopy(_ session: OpaquePointer, _ out: UnsafeMutablePointer<UInt8>, _ count: Int)
@_silgen_name("tg_marker") private func tgMarker(_ session: OpaquePointer) -> Int
@_silgen_name("tg_paint") private func tgPaint(_ session: OpaquePointer, _ x: Int, _ y: Int, _ state: UInt8)
@_silgen_name("tg_max_state") private func tgMaxState(_ session: OpaquePointer) -> UInt8
@_silgen_name("tg_pattern_count") private func tgPatternCount(_ session: OpaquePointer) -> Int
@_silgen_name("tg_pattern_name") private func tgPatternName(_ session: OpaquePointer, _ index: Int, _ out: UnsafeMutablePointer<UInt8>, _ count: Int) -> Int
@_silgen_name("tg_pattern") private func tgPattern(_ session: OpaquePointer, _ index: Int)
@_silgen_name("tg_random") private func tgRandom(_ session: OpaquePointer, _ seed: UInt64)
@_silgen_name("tg_rules") private func tgRules(_ session: OpaquePointer, _ birth: UInt16, _ survival: UInt16) -> Bool
@_silgen_name("tg_elementary_rule") private func tgElementaryRule(_ session: OpaquePointer, _ rule: UInt8) -> Bool

private enum Model: Int, CaseIterable, Identifiable {
    case conway, highLife, hexagonal, elementary, immigration, rainbow, ant, wireworld, brain, generations, custom
    var id: Int { rawValue }
    var name: String {
        ["Conway’s Game of Life", "High Life", "Hexagonal Life", "Elementary 1D", "Immigration Game", "Rainbow Game", "Langton’s Ant", "Wireworld", "Brian’s Brain", "Generations", "Custom Rules"][rawValue]
    }
    var rule: String {
        ["B3/S23", "B36/S23", "B2/S34 · hex neighbors", "Space-time diagram", "Three-color Life", "Six-color Life", "Moving ant", "Heads, tails, conductors", "Firing and refractory", "Fading decay states", "Editable B/S rule"][rawValue]
    }
    func color(_ state: UInt8) -> Color {
        if state == 0 { return .gray.opacity(0.16) }
        switch self {
        case .wireworld: return state == 1 ? .blue : state == 2 ? .red : .orange
        case .brain: return state == 1 ? .cyan : .purple
        case .immigration, .rainbow:
            return [.green, .blue, .orange, .purple, .pink, .cyan][Int(state - 1) % 6]
        case .generations: return .green.opacity(max(0.22, 1.0 - Double(state - 1) * 0.12))
        default: return .green
        }
    }
}

private final class Simulation: ObservableObject {
    static let side = 36
    @Published private(set) var model: Model = .conway
    @Published private(set) var cells = [UInt8](repeating: 0, count: side * side)
    @Published private(set) var marker = -1
    @Published private(set) var generation = 0
    @Published private(set) var patterns: [String] = []
    @Published private(set) var maxState: UInt8 = 1
    private var handle: OpaquePointer
    init() {
        guard let h = tgCreate(0, Self.side, Self.side) else { fatalError("Unable to allocate simulation") }
        handle = h
        refreshModel()
    }
    deinit { tgDestroy(handle) }
    private func refreshModel() {
        maxState = tgMaxState(handle)
        patterns = (0..<tgPatternCount(handle)).map { index in
            var bytes = [UInt8](repeating: 0, count: 128)
            let n = bytes.withUnsafeMutableBufferPointer { tgPatternName(handle, index, $0.baseAddress!, $0.count) }
            return String(decoding: bytes.prefix(n), as: UTF8.self)
        }
        refresh()
    }
    private func refresh() {
        var next = [UInt8](repeating: 0, count: Self.side * Self.side)
        next.withUnsafeMutableBufferPointer { tgCopy(handle, $0.baseAddress!, $0.count) }
        cells = next
        marker = tgMarker(handle)
    }
    func select(_ next: Model) {
        guard next != model, let replacement = tgCreate(next.rawValue, Self.side, Self.side) else { return }
        tgDestroy(handle)
        handle = replacement
        model = next
        generation = 0
        refreshModel()
    }
    var checkpointURL: URL {
        URL.applicationSupportDirectory.appending(path: "experiment-v1-\(model.rawValue).json")
    }
    func save(rule: String, wolfram: Int, speed: Double) throws {
        var bytes = [UInt8](repeating: 0, count: cells.count + 18)
        let count = bytes.withUnsafeMutableBufferPointer { tgSave(handle, $0.baseAddress!, $0.count) }
        guard count > 0 else { throw CocoaError(.fileWriteUnknown) }
        let record = Checkpoint(model: model.rawValue, generation: generation, wolfram: wolfram,
                                rule: rule, speed: speed, bytes: Data(bytes.prefix(count)))
        try FileManager.default.createDirectory(at: checkpointURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(record).write(to: checkpointURL, options: .atomic)
    }
    func restore() throws -> Checkpoint {
        let data = try Data(contentsOf: checkpointURL)
        let c = try JSONDecoder().decode(Checkpoint.self, from: data)
        guard c.model == model.rawValue, (0...1_000_000_000_000).contains(c.generation),
              (0...255).contains(c.wolfram), (0.03...0.8).contains(c.speed),
              let (birth, survival) = ruleMasks(c.rule),
              c.bytes.count > cells.count, c.bytes.count <= cells.count + 18,
              let next = tgCreate(c.model, Self.side, Self.side) else { throw CocoaError(.fileReadCorruptFile) }
        let ok = c.bytes.withUnsafeBytes { tgLoad(next, $0.bindMemory(to: UInt8.self).baseAddress!, $0.count) }
        guard ok, model != .custom || tgRules(next, birth, survival),
              model != .elementary || tgElementaryRule(next, UInt8(c.wolfram)) else {
            tgDestroy(next)
            throw CocoaError(.fileReadCorruptFile)
        }
        tgDestroy(handle)
        handle = next
        generation = c.generation
        refresh()
        return c
    }
    func step() { tgAdvance(handle); generation += 1; refresh() }
    func clear() { tgReset(handle); generation = 0; refresh() }
    func seed(_ index: Int = 0) { tgPattern(handle, index); generation = 0; refresh() }
    func random() { tgRandom(handle, UInt64.random(in: UInt64.min...UInt64.max)); generation = 0; refresh() }
    func paint(_ index: Int, _ state: UInt8) { tgPaint(handle, index % Self.side, index / Self.side, state); refresh() }
    var population: Int { cells.filter { $0 != 0 }.count }
    var canEvolve: Bool { population > 0 || model == .ant || model == .custom || model == .elementary }
    func customRules(_ birth: UInt16, _ survival: UInt16) { _ = tgRules(handle, birth, survival) }
    func elementaryRule(_ rule: UInt8) { _ = tgElementaryRule(handle, rule) }
}

private func ruleMasks(_ rule: String) -> (UInt16, UInt16)? {
    let parts = rule.uppercased().split(separator: "/", omittingEmptySubsequences: false)
    guard parts.count == 2, parts[0].first == "B", parts[1].first == "S" else { return nil }
    func mask(_ digits: Substring) -> UInt16? {
        var result: UInt16 = 0
        for digit in digits {
            guard digit.isASCII, let n = digit.wholeNumberValue, (0...8).contains(n) else { return nil }
            result |= 1 << n
        }
        return result
    }
    guard let b = mask(parts[0].dropFirst()), let s = mask(parts[1].dropFirst()) else { return nil }
    return (b, s)
}

@main struct TesseraGridApp: App { var body: some Scene { WindowGroup { GridScreen() } } }

private struct GridScreen: View {
    @StateObject private var sim = Simulation()
    @StateObject private var explorer = RuleLab()
    @State private var showExplorer = false
    @State private var running = false
    @State private var speed = 0.68
    private var interval: Double { 0.83 - speed }
    @State private var lastCell: Int? = nil
    @State private var strokeState: UInt8 = 1
    @State private var brush: UInt8 = 1
    @State private var rule = "B3/S23"
    @State private var wolfram = 110
    @State private var appliedRule = "B3/S23"
    @State private var hasSave = false
    @State private var savedGeneration: Int?
    @State private var fileError = false
    @State private var replaceSave = false
    private func saveBoard() {
        running = false
        do {
            try sim.save(rule: appliedRule, wolfram: wolfram, speed: speed)
            hasSave = true
            savedGeneration = sim.generation
        } catch { fileError = true }
    }
    private func restoreBoard() {
        running = false
        do {
            let c = try sim.restore()
            speed = c.speed
            wolfram = c.wolfram
            appliedRule = c.rule
            rule = c.rule
            ruleError = false
            savedGeneration = c.generation
        } catch { fileError = true }
    }
    @State private var ruleError = false
    private enum Selection { case models, patterns, brush }
    @State private var selection: Selection?
    @State private var resumeAfterPicker = false
    @State private var showPrivacy = false
    @Environment(\.scenePhase) private var phase
    private let n = Simulation.side
    private func select(_ model: Model) {
        guard model != sim.model else { return }
        running = false; lastCell = nil; brush = 1; rule = "B3/S23"; wolfram = 110; ruleError = false
        appliedRule = rule
        savedGeneration = nil
        sim.select(model)
    }
    private func step() {
        sim.step()
        if !sim.canEvolve { running = false }
    }
    private func run() {
        if running { running = false; return }
        if !sim.canEvolve { sim.seed() }
        step()
        running = sim.canEvolve
    }
    private func applyRule() {
        guard let (b, s) = ruleMasks(rule) else { ruleError = true; return }
        running = false
        ruleError = false
        appliedRule = rule.uppercased()
        sim.customRules(b, s)
    }
    private var grid: some View {
        GeometryReader { outer in
            VStack(spacing: 4) {
                if outer.size.height >= 540 {
                    Text("TesseraGrid Lab").font(.largeTitle.bold())
                }
                Button { openSelection(.models) } label: {
                    Label("Model: \(sim.model.name)", systemImage: "chevron.up.chevron.down")
                        .font(.headline).frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("chooseModel")
                Button("Rule Explorer") { running = false; showExplorer = true }
                    .accessibilityIdentifier("openExplorer")
                    .sheet(isPresented: $showExplorer) { RuleExplorerView(lab: explorer) }
                ScrollView {
                    VStack(spacing: 10) {
                        Text(sim.model.rule).font(.caption).foregroundStyle(.secondary)
                        if sim.model == .custom {
                            HStack {
                                TextField("B3/S23", text: $rule).accessibilityIdentifier("ruleInput").textFieldStyle(.roundedBorder).textInputAutocapitalization(.characters).autocorrectionDisabled()
                                Button("Apply", action: applyRule).buttonStyle(.bordered)
                            }
                            if ruleError { Text("Use B/S notation with digits 0–8.").font(.caption).foregroundStyle(.red) }
                        }
                        if sim.model == .elementary {
                            Stepper("Rule \(wolfram)", value: Binding(get: { wolfram }, set: { value in
                                running = false
                                wolfram = value
                                sim.elementaryRule(UInt8(value))
                                sim.seed()
                            }), in: 0...255)
                        }
                        GeometryReader { geo in
                            Canvas { ctx, size in
                                let w = size.width / CGFloat(n), h = size.height / CGFloat(n)
                                for y in 0..<n { for x in 0..<n {
                                    let i = y*n+x
                                    let rect = CGRect(x: CGFloat(x)*w, y: CGFloat(y)*h, width: max(0,w-0.6), height: max(0,h-0.6))
                                    ctx.fill(Path(rect), with: .color(sim.marker == i ? .red : sim.model.color(sim.cells[i])))
                                }}
                            }.accessibilityLabel("Simulation grid").accessibilityIdentifier("grid").contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { v in
                                guard geo.size.width > 0, geo.size.height > 0, v.location.x >= 0, v.location.y >= 0, v.location.x < geo.size.width, v.location.y < geo.size.height else { return }
                                let x = min(n-1, Int(v.location.x / geo.size.width * CGFloat(n))), y = min(n-1, Int(v.location.y / geo.size.height * CGFloat(n)))
                                let i = y*n+x
                                if lastCell == nil { running = false; strokeState = sim.cells[i] == brush ? 0 : brush }
                                if lastCell != i { sim.paint(i, strokeState); lastCell = i }
                            }.onEnded { _ in lastCell = nil })
                        }.aspectRatio(1, contentMode: .fit).frame(maxWidth: min(max(1, outer.size.width - 32), 500))
                        Text("Generation: \(sim.generation)  •  Population: \(sim.population)").font(.subheadline).monospacedDigit()
                        HStack {
                            Button(running ? "Pause" : "Run", action: run)
                            Button("Step") { running = false; if !sim.canEvolve { sim.seed() }; step() }
                            Button("Clear") { running = false; sim.clear() }
                        }.buttonStyle(.borderedProminent)
                        HStack {
                            Button("Patterns") { openSelection(.patterns) }.buttonStyle(.bordered)
                            Button("Random") { running = false; sim.random() }.buttonStyle(.bordered).disabled(sim.model == .ant)
                            if sim.maxState > 1 {
                                Button("State \(brush)") { openSelection(.brush) }
                                    .accessibilityLabel("Brush, State \(brush)")
                            }
                        }
                        Text(running ? "Simulation running" : "Tap Run to start.").font(.footnote).foregroundStyle(.secondary)
                        HStack { Text("Speed"); Slider(value: $speed, in: 0.03...0.8).accessibilityLabel("Speed").accessibilityValue("\(Int((interval * 1000).rounded())) milliseconds per step") }
                        GroupBox {
                            HStack {
                                Button("Save") {
                                    running = false
                                    if hasSave { replaceSave = true }
                                    else { saveBoard() }
                                }
                                .disabled(sim.model == .custom && rule.uppercased() != appliedRule)
                                .alert("Replace saved experiment?", isPresented: $replaceSave) {
                                    Button("Replace", role: .destructive, action: saveBoard)
                                    Button("Cancel", role: .cancel) {}
                                }
                                Button("Restore", action: restoreBoard)
                                    .disabled(!hasSave)
                            }.buttonStyle(.bordered)
                            Text(sim.model == .custom && rule.uppercased() != appliedRule ? "Apply your rule before saving." :
                                savedGeneration.map { "Saved generation \($0) on this device." } ?? "One saved experiment per model on this device.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }.alert("Couldn’t save or restore this experiment.", isPresented: $fileError) {
                            Button("OK", role: .cancel) {}
                        }
                        VStack(spacing: 3) {
                            Text("By James Temple").font(.footnote.weight(.semibold))
                            Text("Open source • MIT License").font(.caption2)
                            Button("Privacy Policy") { running = false; showPrivacy = true }.font(.footnote).padding(.vertical, 8)
                        }.foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding().frame(maxWidth: 550).frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func openSelection(_ next: Selection) {
        resumeAfterPicker = running
        running = false
        selection = next
    }

    private func closeSelection() {
        selection = nil
        if resumeAfterPicker && phase == .active { running = true }
        resumeAfterPicker = false
    }

    private func choices(_ kind: Selection) -> some View {
        NavigationStack {
            List {
                switch kind {
                case .models:
                    ForEach(Model.allCases) { model in
                        Button {
                            if model != sim.model {
                                resumeAfterPicker = false
                                select(model)
                            }
                            closeSelection()
                        } label: {
                            HStack {
                                Text(model.name)
                                Spacer()
                                if model == sim.model { Image(systemName: "checkmark") }
                            }
                        }
                        .accessibilityIdentifier("model-\(model.rawValue)")
                        .accessibilityAddTraits(model == sim.model ? .isSelected : [])
                    }
                case .patterns:
                    ForEach(Array(sim.patterns.enumerated()), id: \.offset) { i, name in
                        Button(name) {
                            resumeAfterPicker = false
                            sim.seed(i)
                            closeSelection()
                        }
                    }
                case .brush:
                    ForEach(1...Int(sim.maxState), id: \.self) { state in
                        Button {
                            brush = UInt8(state)
                            closeSelection()
                        } label: {
                            HStack {
                                Circle().fill(sim.model.color(UInt8(state))).frame(width: 20, height: 20)
                                Text("State \(state)")
                                Spacer()
                                if state == Int(brush) { Image(systemName: "checkmark") }
                            }
                        }
                        .accessibilityIdentifier("brush-\(state)")
                    }
                }
            }
            .navigationTitle(kind == .models ? "Simulation model" : kind == .patterns ? "Patterns" : "Brush")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { closeSelection() }
                }
            }
        }
    }

    var body: some View {
        Group {
            if let selection { choices(selection) } else { grid }
        }.onChange(of: sim.model, initial: true) { _, _ in
            hasSave = FileManager.default.fileExists(atPath: sim.checkpointURL.path)
        }.sheet(isPresented: $showPrivacy) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("TesseraGrid Lab").font(.title.bold())
                        Text("Effective December 15, 2026").font(.caption)
                        Text("Simulations run locally on your device. Saved experiments stay in app storage and may be included in device backups. This application does not collect, transmit, sell or share personal information. It has no analytics, telemetry, advertising, tracking SDKs, accounts or cloud synchronization. No internet connection is required.")
                        Text("Apple may independently process App Store transactions and device diagnostics under its own privacy policies and settings.")
                        Link("Privacy policy on GitHub", destination: URL(string: "https://github.com/James-HoneyBadger/Tessera_Grid_Apple/blob/main/PRIVACY.md")!)
                        Link("Contact the developer", destination: URL(string: "https://github.com/James-HoneyBadger/Tessera_Grid_Apple/issues")!)
                    }.padding().frame(maxWidth: 550, alignment: .leading)
                }.navigationTitle("Privacy Policy")
                 .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showPrivacy = false } } }
            }
        }.task(id: running) {
            while running && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                if running && !Task.isCancelled { step() }
            }
        }.onChange(of: phase) { _, p in if p != .active { running = false; resumeAfterPicker = false } }
    }
}

@_silgen_name("tg_lab_new") private func newLab() -> OpaquePointer
@_silgen_name("tg_lab_free") private func freeLab(_ lab: OpaquePointer)
@_silgen_name("tg_lab_action") private func labAction(_ lab: OpaquePointer, _ op: UInt32, _ arg: Int, _ text: UnsafePointer<UInt8>?, _ length: Int) -> UnsafeMutablePointer<CChar>?
@_silgen_name("tg_lab_release") private func releaseLabText(_ text: UnsafeMutablePointer<CChar>)

private struct ExplorerRule: Codable, Equatable {
    var version = 1
    var seed: UInt32 = 1981
    var mode = 0
    var diamond = false
    var radius = 1
    var states = 2
    var activation = 35
    var density = 30
    var quiet = true
    var notation = "B3/S23"
}

private struct ExplorerFrame: Decodable {
    let rule: ExplorerRule
    let code: String
    let cells: [UInt8]
    let generation, population, cursor, count: Int
    let notice, error, exported: String?
}

private struct ExplorerBookmark: Codable, Equatable, Identifiable {
    var id: String { name }
    let name: String
    let generation: Int
    let rle: String
}

private struct ExplorerBookmarkStore: Codable, Equatable {
    var version = 1
    var entries: [ExplorerBookmark] = []
    static let limit = 64
    static let bytes = 1_048_576
    static var url: URL { URL.applicationSupportDirectory.appending(path: "explorer-bookmarks-v1.json") }

    func validate() throws {
        guard version == 1, entries.count <= Self.limit,
              Set(entries.map(\.name)).count == entries.count else { throw CocoaError(.fileReadCorruptFile) }
        for entry in entries {
            guard !entry.name.isEmpty, entry.name == entry.name.trimmingCharacters(in: .whitespacesAndNewlines),
                  entry.name.count <= 64, entry.generation >= 0, entry.rle.utf8.count <= 32768,
                  entry.rle.hasPrefix("#C TG1-") else { throw CocoaError(.fileReadCorruptFile) }
            let handle = newLab()
            defer { freeLab(handle) }
            let bytes = Array(entry.rle.utf8)
            let response = bytes.withUnsafeBufferPointer { labAction(handle, 4, 0, $0.baseAddress, $0.count) }
            guard let response else { throw CocoaError(.fileReadCorruptFile) }
            defer { releaseLabText(response) }
            guard let frame = try? JSONDecoder().decode(ExplorerFrame.self, from: Data(bytes: response, count: strlen(response))),
                  frame.error == nil else { throw CocoaError(.fileReadCorruptFile) }
        }
    }
    static func load(from url: URL) throws -> Self {
        guard FileManager.default.fileExists(atPath: url.path) else { return Self() }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: bytes + 1) ?? Data()
        guard data.count <= bytes else { throw CocoaError(.fileReadCorruptFile) }
        let value = try JSONDecoder().decode(Self.self, from: data)
        try value.validate()
        return value
    }
    func save(to url: URL) throws {
        try validate()
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.bytes else { throw CocoaError(.fileWriteOutOfSpace) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}

private final class RuleLab: ObservableObject {
    enum Action: UInt32 { case read, step, restart, seek, load, rle, json }
    private let handle = newLab()
    @Published private(set) var frame: ExplorerFrame?
    @Published var message = ""
    @Published var running = false
    @Published var draft = ExplorerRule()
    @Published var stop = 0
    @Published private(set) var bookmarks: [ExplorerBookmark] = []
    @Published private(set) var bookmarkError: String?
    private var store = ExplorerBookmarkStore()
    private let bookmarkURL: URL
    init(bookmarkURL: URL = ExplorerBookmarkStore.url) {
        self.bookmarkURL = bookmarkURL
        perform(.read)
        do {
            store = try ExplorerBookmarkStore.load(from: bookmarkURL)
            bookmarks = store.entries
        } catch { bookmarkError = "Bookmarks unavailable; existing file preserved." }
    }
    deinit { freeLab(handle) }

    private func updateBookmarks(_ proposed: ExplorerBookmarkStore) {
        guard bookmarkError == nil else { message = "Bookmark storage unavailable."; return }
        do {
            guard try ExplorerBookmarkStore.load(from: bookmarkURL) == store else {
                message = "Bookmarks changed on disk; reopen the app."; return
            }
            try proposed.save(to: bookmarkURL)
            store = proposed
            bookmarks = store.entries
        } catch { message = "Could not save bookmarks; previous file preserved." }
    }
    func bookmark(_ input: String) {
        running = false
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 64, bookmarks.count < ExplorerBookmarkStore.limit,
              !bookmarks.contains(where: { $0.name == name }), let frame else {
            message = "Use a unique name (1–64 characters); maximum 64 bookmarks."; return
        }
        guard let response = labAction(handle, Action.rle.rawValue, 0, nil, 0) else { message = "Explorer unavailable."; return }
        defer { releaseLabText(response) }
        guard let snapshot = try? JSONDecoder().decode(ExplorerFrame.self, from: Data(bytes: response, count: strlen(response))),
              let rle = snapshot.exported else { message = "Could not read selected frame."; return }
        var proposed = store
        proposed.entries.append(ExplorerBookmark(name: name, generation: frame.generation, rle: rle))
        updateBookmarks(proposed)
        if bookmarks.contains(where: { $0.name == name }) { message = "Selected frame bookmarked." }
    }
    func removeBookmark(_ name: String) {
        var proposed = store
        proposed.entries.removeAll { $0.name == name }
        updateBookmarks(proposed)
        if !bookmarks.contains(where: { $0.name == name }) { message = "Bookmark removed." }
    }

    func perform(_ action: Action, _ value: Int = 0, text: String = "") {
        if action != .step { running = false }
        guard text.utf8.count <= 32768 else { message = "Input exceeds 32 KiB."; return }
        let bytes = Array(text.utf8)
        let result = bytes.withUnsafeBufferPointer {
            labAction(handle, action.rawValue, value, $0.baseAddress, $0.count)
        }
        guard let result else { running = false; message = "Explorer unavailable."; return }
        defer { releaseLabText(result) }
        let data = Data(bytes: result, count: strlen(result))
        guard let next = try? JSONDecoder().decode(ExplorerFrame.self, from: data) else {
            running = false; message = "Couldn’t read board."; return
        }
        if let error = next.error { message = error; return }
        frame = next
        if action == .load { draft = next.rule }
        message = next.notice ?? ""
        if next.notice != nil { running = false }
        if let exported = next.exported {
            UIPasteboard.general.string = exported
            message = action == .json ? "Rule JSON copied" : "Board RLE copied"
        }
    }

    func apply(random: Bool = false) {
        if random { draft.seed = UInt32.random(in: .min ... .max) }
        if let data = try? JSONEncoder().encode(draft) {
            perform(.load, text: String(decoding: data, as: UTF8.self))
        }
    }
}

private struct RuleExplorerView: View {
    @ObservedObject var lab: RuleLab
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var incoming = ""
    @State private var bookmarkName = ""
    private let modes = ["Birth / Survival", "Anisotropic", "Isotropic", "Totalistic", "Shell-totalistic", "State-totalistic"]
    private let colors: [Color] = [.black, .mint, .orange, .cyan, .pink, .purple, .yellow, .white]

    private func board(_ f: ExplorerFrame) -> some View {
        VStack(spacing: 8) {
            Text(f.rule.mode == 0 ? f.rule.notation : modes[f.rule.mode]).font(.headline)
            Canvas { context, size in
                let width = size.width / 48
                for (i, v) in f.cells.enumerated() where v != 0 {
                    let rect = CGRect(x: CGFloat(i % 48) * width, y: CGFloat(i / 48) * width,
                                      width: width - 0.4, height: width - 0.4)
                    context.fill(Path(rect), with: .color(colors[Int(v)]))
                }
            }
            .background(Color(red: 0.07, green: 0.13, blue: 0.19))
            .aspectRatio(1, contentMode: .fit).frame(maxWidth: 420)
            .accessibilityLabel("48 by 48 wrapping board")
            Text("Generation \(f.generation) • Population \(f.population)").monospacedDigit()
                .accessibilityIdentifier("explorerStats")
            HStack {
                Text("History")
                Slider(value: Binding(get: { Double(f.cursor) }, set: { lab.perform(.seek, Int($0)) }),
                       in: 0...Double(max(1, f.count - 1)), step: 1).disabled(f.count < 2)
            }
            HStack {
                Button(lab.running ? "Pause" : "Run") { lab.message = ""; lab.running.toggle() }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("explorerRun")
                Button("Step") { lab.running = false; lab.perform(.step, lab.stop) }
                Button("Restart") { lab.perform(.restart) }
            }.buttonStyle(.bordered)
            if !lab.message.isEmpty { Text(lab.message).font(.callout.bold()).foregroundStyle(.primary) }
            Picker("Stop", selection: $lab.stop) {
                Text("Manual").tag(0)
                Text("Population").tag(1)
                Text("Repeat").tag(2)
                Text("Motion").tag(3)
            }.pickerStyle(.menu).accessibilityIdentifier("explorerStop")
            Text("Exact or motion-aware repeat within 256 steps. Shift is signed x/y in cells; population alone does not imply repetition.")
                .font(.footnote).foregroundStyle(.secondary)
            HStack {
                Button("Blinker") { lab.perform(.load, text: "x = 3, y = 1, rule = B3/S23\n3o!") }
                Button("Collision") { lab.perform(.load, text: "x = 14, y = 14, rule = B3/S23\nbo$2bo$3o9$11b3o$11bo$12bo!") }
                Button("Glider") { lab.perform(.load, text: "x = 3, y = 3, rule = B3/S23\nbo$2bo$3o!") }
            }.buttonStyle(.bordered)
        }
    }

    private var settings: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Rule mode", selection: $lab.draft.mode) {
                    ForEach(modes.indices, id: \.self) { Text(modes[$0]).tag($0) }
                }.pickerStyle(.menu)
                if lab.draft.mode == 0 {
                    TextField("B3/S23", text: $lab.draft.notation).textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled().textInputAutocapitalization(.characters)
                        .accessibilityIdentifier("explorerNotation")
                    Text("Birth / Survival • B3/S23, B2/S/C3 or 23/3/4").font(.footnote)
                } else {
                    Picker("Neighborhood", selection: $lab.draft.diamond) {
                        Text("Moore").tag(false)
                        Text("von Neumann").tag(true)
                    }.pickerStyle(.segmented)
                    Stepper("Radius \(lab.draft.radius)", value: $lab.draft.radius, in: 1...3)
                    Stepper("States \(lab.draft.states)", value: $lab.draft.states, in: 2...8)
                    Stepper("Activation \(lab.draft.activation)%", value: $lab.draft.activation, in: 0...100)
                    Toggle("Keep empty neighborhoods empty", isOn: $lab.draft.quiet)
                }
                Stepper("Starting density \(lab.draft.density)%", value: $lab.draft.density, in: 0...100)
                HStack {
                    Button("Apply") { lab.apply() }
                    Button(lab.draft.mode == 0 ? "New board" : "New rule") { lab.apply(random: true) }
                }.buttonStyle(.bordered)
            }
        }
    }

    private func sharing(_ f: ExplorerFrame) -> some View {
        GroupBox("Share or import") {
            VStack(spacing: 10) {
                Text(f.code).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
                HStack {
                    ShareLink(item: f.code) { Label("Code", systemImage: "square.and.arrow.up") }
                    Button("Copy JSON") { lab.perform(.json) }
                    Button("Copy RLE") { lab.perform(.rle) }
                }.font(.callout)
                TextField("TG1 code, B/S, JSON or RLE", text: $incoming, axis: .vertical)
                    .lineLimit(2...5).textFieldStyle(.roundedBorder).autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Import") { lab.perform(.load, text: incoming) }.disabled(incoming.isEmpty)
            }
        }
    }

    private var bookmarkSection: some View {
        GroupBox("Experiment bookmarks") {
            VStack(alignment: .leading, spacing: 10) {
                if let error = lab.bookmarkError {
                    Text(error).font(.footnote)
                } else {
                    HStack {
                        TextField("Bookmark name", text: $bookmarkName).textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("explorerBookmarkName")
                        Button("Save") { lab.bookmark(bookmarkName)
                            if lab.bookmarks.contains(where: { $0.name == bookmarkName.trimmingCharacters(in: .whitespacesAndNewlines) }) { bookmarkName = "" }
                        }.disabled(bookmarkName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .accessibilityIdentifier("explorerBookmarkSave")
                    }
                    ForEach(lab.bookmarks) { bookmark in
                        VStack(alignment: .leading) {
                            Text("\(bookmark.name) • gen \(bookmark.generation)").font(.subheadline)
                            HStack {
                                Button("Restore") { lab.perform(.load, text: bookmark.rle) }
                                    .accessibilityIdentifier("explorerBookmarkRestore-\(bookmark.name)")
                                ShareLink(item: bookmark.rle) { Label("RLE", systemImage: "square.and.arrow.up") }
                                Button(role: .destructive) { lab.removeBookmark(bookmark.name) } label: { Image(systemName: "trash") }
                                    .accessibilityLabel("Remove \(bookmark.name)")
                            }.font(.callout)
                        }
                    }
                }
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let f = lab.frame {
                    VStack(spacing: 14) {
                        board(f)
                        settings
                        sharing(f)
                        bookmarkSection
                        if !lab.message.isEmpty { Text(lab.message).font(.callout) }
                    }.padding().frame(maxWidth: 550).frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Rule Explorer").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .scrollDismissesKeyboard(.interactively)
        }
        .onDisappear { lab.running = false }
        .onChange(of: phase) { _, p in if p != .active { lab.running = false } }
        .task(id: lab.running) {
            while lab.running && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                if lab.running && !Task.isCancelled { lab.perform(.step, lab.stop) }
            }
        }
    }
}
