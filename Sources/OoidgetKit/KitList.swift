/// What a screen keeps of an `ooidget_list` (the kit's component, kit/): its rows, the one selected and how far it is
/// scrolled. The screen puts `members` in its state and hands it the commands it hears (`handle`) and what the window
/// wrote (`wrote`: a scroll by the wheel).
public struct KitList {
    /// One row of the list: its id, its title and the detail at its end.
    public struct Row: Equatable, Sendable {
        /// What it is selected by: no two rows of a list have one (a list that does traps as it is sent).
        public var id: String
        public var title: String
        /// Shown at the row's end.
        public var detail: String

        public init(id: String, title: String, detail: String = "") {
            self.id = id
            self.title = title
            self.detail = detail
        }
    }

    /// What a click or a key on the list asked for.
    public enum Event: Equatable, Sendable {
        /// The row is the selection now.
        case selected(Row)
        /// A double click, or Return: the app's to open.
        case opened(Row)
    }

    /// A row's height, in design units: the component's.
    public static let rowHeight = 28.0

    public var rows: [Row] { didSet { sent = Sent() } }
    /// The selected row's id; kept while no row has it.
    public var selection: String?
    /// How far it is scrolled, as asked: past the list's end it shows the end.
    public private(set) var scrollY = 0.0
    /// The list's name: its members' prefix, and what its commands say. Two lists of a screen need two names.
    public let name: String
    /// The rows as they are sent, made when first needed: unchanged, they are compared in no time and not made again.
    private var sent = Sent()

    public init(_ rows: [Row] = [], selection: String? = nil, name: String = "") {
        self.rows = rows
        self.selection = selection
        self.name = name
    }

    /// The members of the screen's state: "rows", "selected" (the row's index, -1: none) and "scrollY"; a named list's
    /// "<name>Rows", "<name>Selected" and "<name>ScrollY", which the screen's component binds to the list's, giving it
    /// the name too (its "name").
    public var members: [String: JSON] {
        let (json, indices) = sent.encoded(rows)
        let selected = selection.flatMap { indices[$0] } ?? -1
        return [
            member("rows"): json, member("selected"): .number(Double(selected)), member("scrollY"): .number(scrollY),
        ]
    }

    /// Scrolls so the row of `id` is the first in sight (or as near as the list's end lets it be); false: no such row.
    @discardableResult public mutating func scroll(to id: String) -> Bool {
        guard let index = sent.encoded(rows).indices[id] else { return false }
        scrollY = Double(index) * Self.rowHeight
        return true
    }

    /// A command of this list's, done: a selection made, and the list scrolled as it asks to show it - what the
    /// screen does next (`scroll(to:)`) stands. Nil for any other command, or one for a row it no longer has.
    @discardableResult public mutating func handle(_ command: String, _ params: JSON) -> Event? {
        guard command == "listSelect" || command == "listOpen", params["list"]?.string == name,
            let id = params["id"]?.string, let index = sent.encoded(rows).indices[id]
        else { return nil }
        let row = rows[index]
        guard command == "listSelect" else { return .opened(row) }
        selection = id
        if let asked = params["scrollY"]?.number { scrollY = asked }
        return .selected(row)
    }

    /// What the window wrote (`Screen.wrote`): how far the wheel scrolled the list.
    public mutating func wrote(_ patch: JSON) {
        if let scrolled = patch[member("scrollY")]?.number { scrollY = scrolled }
    }

    private func member(_ key: String) -> String {
        name.isEmpty ? key : name + key.prefix(1).uppercased() + key.dropFirst()
    }

    /// The rows' JSON and each id's index, for one value of `rows` (a changed one gets another).
    private final class Sent {
        private var made: (json: JSON, indices: [String: Int])?

        func encoded(_ rows: [Row]) -> (json: JSON, indices: [String: Int]) {
            if let made { return made }
            let json = JSON.array(
                rows.map { ["id": .string($0.id), "title": .string($0.title), "detail": .string($0.detail)] })
            var indices: [String: Int] = Dictionary(minimumCapacity: rows.count)
            for (index, row) in rows.enumerated() {
                let first = indices.updateValue(index, forKey: row.id) == nil
                precondition(first, "two rows of a list have the id \(row.id)")
            }
            made = (json, indices)
            return (json, indices)
        }
    }
}
