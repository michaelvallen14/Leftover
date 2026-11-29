import SwiftUI

extension View {
    /// An amount field: number keypad, and anything that isn't a number is
    /// removed as it's typed or pasted (see `AmountInput`).
    func amountInput(_ text: Binding<String>) -> some View {
        self
            .keyboardType(.decimalPad)
            .onChange(of: text.wrappedValue) { _, newValue in
                let clean = AmountInput.sanitise(newValue)
                if clean != newValue { text.wrappedValue = clean }
            }
    }
}
