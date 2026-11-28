import SwiftUI
import SwiftData

/// New or edit a custom category: name, icon, colour, and whether it counts
/// toward the weekly budget.
struct CategoryFormView: View {
    enum Mode: Identifiable {
        case add
        case edit(CustomCategory)

        var id: String {
            switch self {
            case .add: "add"
            case .edit(let category): category.id.uuidString
            }
        }
    }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var systemImage = CategoryCatalog.customSymbols[0]
    @State private var colorHex = CategoryCatalog.customColors[3]
    @State private var countsTowardBudget = true
    @State private var problem: CategoryNameCheck.Problem?
    @FocusState private var nameFocused: Bool

    private let iconColumns = Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.s), count: 6)
    private let colorColumns = Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.s), count: 8)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: Theme.Spacing.s) {
                        ZStack {
                            Circle().fill(Color(hex: colorHex))
                            Image(systemName: systemImage)
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 72, height: 72)
                        .accessibilityHidden(true)
                        Text(name.isEmpty ? "New category" : name)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    .frame(maxWidth: .infinity)
                    .animation(Theme.Motion.standard, value: colorHex)
                    .animation(Theme.Motion.standard, value: systemImage)
                }
                .listRowBackground(Color.clear)

                Section {
                    TextField("Name (e.g. Gym, Pets)", text: $name)
                        .textInputAutocapitalization(.words)
                        .focused($nameFocused)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .onChange(of: name) { problem = nil }
                } footer: {
                    if let problem {
                        Text(message(for: problem))
                            .foregroundStyle(Theme.Colors.coral)
                    }
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    LazyVGrid(columns: iconColumns, spacing: Theme.Spacing.s) {
                        ForEach(CategoryCatalog.customSymbols, id: \.self) { symbol in
                            Button { systemImage = symbol } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(symbol == systemImage ? Color(hex: colorHex) : Theme.Colors.textPrimary)
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(symbol == systemImage ? Color.white : Theme.Colors.chipFill))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(symbol.replacingOccurrences(of: ".", with: " "))
                            .accessibilityAddTraits(symbol == systemImage ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, Theme.Spacing.xs)
                } header: {
                    header("Icon")
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    LazyVGrid(columns: colorColumns, spacing: Theme.Spacing.s) {
                        ForEach(CategoryCatalog.customColors, id: \.self) { hex in
                            Button { colorHex = hex } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 30, height: 30)
                                    .padding(4)
                                    .overlay(Circle().strokeBorder(Theme.Colors.textPrimary, lineWidth: hex == colorHex ? 2 : 0))
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Colour \(CategoryCatalog.customColors.firstIndex(of: hex).map { $0 + 1 } ?? 0)")
                            .accessibilityAddTraits(hex == colorHex ? .isSelected : [])
                        }
                    }
                } header: {
                    header("Colour")
                }
                .listRowBackground(GroupedRowFill())

                Section {
                    Toggle("Counts toward weekly budget", isOn: $countsTowardBudget)
                        .tint(Theme.Colors.mint)
                        .foregroundStyle(Theme.Colors.textPrimary)
                } footer: {
                    Text("Leftover's AI will suggest it for new merchants too.")
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .listRowBackground(GroupedRowFill())
            }
            .scrollContentBackground(.hidden)
            .appBackground()
            .navigationTitle(isEditing ? "Edit category" : "New category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: prefill)
        }
    }

    private var isEditing: Bool {
        if case .edit = mode { true } else { false }
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(Theme.Fonts.sectionHeader)
            .tracking(0.8)
            .foregroundStyle(Theme.Colors.textSecondary)
    }

    private func message(for problem: CategoryNameCheck.Problem) -> String {
        switch problem {
        case .empty: "Give it a name."
        case .tooLong: "Keep it under \(CategoryNameCheck.maxLength) characters."
        case .taken: "There's already a category with that name."
        }
    }

    private func prefill() {
        switch mode {
        case .add:
            nameFocused = true
        case .edit(let category):
            name = category.name
            systemImage = category.systemImage
            colorHex = UInt32(truncatingIfNeeded: category.colorHex)
            countsTowardBudget = category.countsTowardBudget
        }
    }

    private func save() {
        let editor = CategoryEditor(context: context)
        do {
            switch mode {
            case .add:
                try editor.create(name: name, systemImage: systemImage, colorHex: colorHex, countsTowardBudget: countsTowardBudget)
            case .edit(let category):
                try editor.update(category, name: name, systemImage: systemImage, colorHex: colorHex, countsTowardBudget: countsTowardBudget)
            }
            dismiss()
        } catch let error as CategoryEditor.InvalidName {
            withAnimation(Theme.Motion.standard) { problem = error.problem }
        } catch {
            problem = .empty
        }
    }
}
