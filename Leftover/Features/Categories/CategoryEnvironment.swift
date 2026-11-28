import SwiftUI

extension EnvironmentValues {
    /// Built-in plus custom categories. Set once at the app's root from the
    /// saved custom categories, so every screen sees the same list.
    @Entry var categoryCatalog = CategoryCatalog()
}
