import SwiftData

/// The first shipped shape of the store.
///
/// When a model changes, add `TodoSchemaV2` with the new models, list it in
/// `TodoMigrationPlan.schemas`, and describe the step from V1 in `stages`. Without a plan, a
/// change SwiftData cannot migrate on its own would make the store fail to open.
public enum TodoSchemaV1: VersionedSchema {
    public static let versionIdentifier = Schema.Version(1, 0, 0)

    public static var models: [any PersistentModel.Type] {
        [TodoItem.self, TodoList.self]
    }
}

public enum TodoMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [TodoSchemaV1.self]
    }

    public static var stages: [MigrationStage] {
        []
    }
}
