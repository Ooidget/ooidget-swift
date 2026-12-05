import OoidgetKit

/// Where each part stands among its group's children, for as long as its view lives. The host knows a part by its place
/// (its path), so one that keeps its place keeps the focus and an edit under way when the bundle is replaced: a part
/// keeps the place it first took, a part gone leaves a gap there, and a new one goes after the rest.
struct ChildPlaces {
    private var order: [String: [String]] = [:]
    private var components: [String: String] = [:]

    /// The component name of a group, the same for as long as the view lives.
    mutating func component(for group: String) -> String {
        if let known = components[group] { return known }
        let made = "sui_group\(components.count)"
        components[group] = made
        return made
    }

    /// The parts' entries in their places, gaps between where parts have gone.
    mutating func arrange(_ parts: [(id: String, entry: JSON)], in group: String) -> [JSON] {
        var known = order[group] ?? []
        let entries = Dictionary(parts.map { ($0.id, $0.entry) }) { first, _ in first }
        var placed = Set(known)
        known += parts.map(\.id).filter { placed.insert($0).inserted }
        order[group] = known
        let gap: JSON = ["use": "sui_gap", "frame": ["l": 0, "t": 0, "w": 0, "h": 0]]
        return known.map { entries[$0] ?? gap }
    }
}
