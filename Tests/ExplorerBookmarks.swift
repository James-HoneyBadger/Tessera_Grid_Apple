// Compiled with the production bookmark store and Rust bridge extracted from App/TesseraGrid.swift.
@main struct BookmarkCheck {
    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let handle = newLab()
        defer { freeLab(handle) }
        func action(_ op: UInt32, _ arg: Int = 0, _ text: String = "") -> ExplorerFrame {
            let bytes = Array(text.utf8)
            let response = bytes.withUnsafeBufferPointer { labAction(handle, op, arg, $0.baseAddress, $0.count) }!
            defer { releaseLabText(response) }
            return try! JSONDecoder().decode(ExplorerFrame.self, from: Data(bytes: response, count: strlen(response)))
        }
        let initial = action(4, 0, "x = 3, y = 3, rule = B3/S23\nbo$2bo$3o!")
        precondition(initial.error == nil)
        for _ in 0..<3 { precondition(action(1, 3).notice == nil) }
        let moved = action(1, 3)
        precondition(moved.notice == "Translating repeat · period 4 · shift (+1,+1) · matches generation 0")
        let rle = action(5).exported!
        let store = ExplorerBookmarkStore(entries: [ExplorerBookmark(name: "glider", generation: moved.generation, rle: rle)])
        let empty = try ExplorerBookmarkStore.load(from: url)
        precondition(empty == ExplorerBookmarkStore())
        try store.save(to: url)
        let loaded = try ExplorerBookmarkStore.load(from: url)
        precondition(loaded == store)
        let restored = action(4, 0, loaded.entries[0].rle)
        precondition(restored.cells == moved.cells && restored.rule == moved.rule && restored.generation == 0)
        let original = try Data(contentsOf: url)
        var invalid = store
        invalid.entries.append(store.entries[0])
        do { try invalid.save(to: url); fatalError("duplicate bookmark accepted") } catch {}
        let afterDuplicate = try Data(contentsOf: url)
        precondition(afterDuplicate == original)
        invalid = store
        invalid.entries = [ExplorerBookmark(name: "invalid", generation: 0, rle: "#C TG1-!")]
        do { try invalid.save(to: url); fatalError("invalid board accepted") } catch {}
        let afterBadBoard = try Data(contentsOf: url)
        precondition(afterBadBoard == original)
        try Data(repeating: 0, count: ExplorerBookmarkStore.bytes+1).write(to: url)
        do { _ = try ExplorerBookmarkStore.load(from: url); fatalError("oversized store accepted") } catch {}
        print("PASS native Swift bookmark store: exact restore, motion bridge, duplicate and corrupt/oversize rejection, previous file preserved")
    }
}
