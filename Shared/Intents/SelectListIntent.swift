import AppIntents
import WidgetKit

/// The configuration of the Tasks widget: which list it shows. Edited by long-pressing the widget.
struct SelectListIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose List"
    static let description = IntentDescription("Choose which list the widget shows.")

    @Parameter(title: "List")
    var list: ListEntity?
}
