import SwiftUI
import WidgetKit

@main
struct LeftoverWidgetBundle: WidgetBundle {
    var body: some Widget {
        BudgetWidget()
        BudgetLockScreenWidget()
    }
}
