import Foundation
import SwiftData

/// A list the user made. Deleting a list deletes the tasks in it.
@Model
public final class TodoList {
    @Attribute(.unique) public var id: UUID
    public var name: String
    /// SF Symbol name.
    public var symbol: String
    /// Colour as `#RRGGBB`.
    public var colorHex: String
    public var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \TodoItem.list)
    public var items: [TodoItem] = []

    public init(
        id: UUID = UUID(),
        name: String,
        symbol: String = ListPalette.defaultSymbol,
        colorHex: String = ListPalette.defaultColorHex,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.createdAt = createdAt
    }
}

/// The symbols and colours offered when making a list.
public enum ListPalette {
    public static let defaultSymbol = "list.bullet"
    public static let defaultColorHex = "#0C2965"

    public static let symbols = [
        "list.bullet", "house.fill", "briefcase.fill", "cart.fill", "book.fill",
        "heart.fill", "airplane", "dumbbell.fill", "graduationcap.fill", "gift.fill",
        "leaf.fill", "pawprint.fill", "music.note", "gamecontroller.fill", "fork.knife",
        "banknote.fill", "wrench.and.screwdriver.fill", "lightbulb.fill",
    ]

    public static let colors = [
        "#026C47", "#441587", "#780909", "#0C2965", "#3498DB",
        "#C0392B", "#D35400", "#B7950B", "#16A085", "#8E44AD",
        "#2C3E50", "#D81B60",
    ]
}
