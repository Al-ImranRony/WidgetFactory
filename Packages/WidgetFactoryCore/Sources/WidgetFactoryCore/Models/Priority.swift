import Foundation

public enum Priority: Int, CaseIterable, Codable, Sendable, Identifiable, Comparable {
    case none = 0
    case low
    case medium
    case high

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .none: "None"
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }

    /// The marker shown next to a task's title: `!`, `!!` or `!!!`. Empty for `.none`.
    public var marker: String {
        String(repeating: "!", count: rawValue)
    }

    public static func < (lhs: Priority, rhs: Priority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
