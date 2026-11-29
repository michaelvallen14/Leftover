import Foundation
import SwiftData
import Testing
@testable import Leftover

struct CategoryIDTests {
    @Test("Built-ins keep their stored raw values")
    func builtInRaw() {
        #expect(CategoryID.foodAndDrink.rawValue == "food_drink")
        #expect(CategoryID(rawValue: "groceries").builtIn == .groceries)
        #expect(CategoryID.groceries.customID == nil)
    }

    @Test("Custom IDs round-trip through their stored string")
    func customRoundTrip() {
        let uuid = UUID()
        let id = CategoryID.custom(uuid)
        #expect(id.builtIn == nil)
        #expect(CategoryID(rawValue: id.rawValue).customID == uuid)
    }

    @Test("A deleted custom category shows as Other")
    func missingFallsBack() {
        #expect(CategoryCatalog().info(for: .custom(UUID())).id == .other)
    }

    @Test("Custom categories come after the built-ins")
    func catalogOrder() {
        let gym = CategoryInfo(id: .custom(UUID()), name: "Gym", systemImage: "dumbbell", colorHex: 0xB0397A,
                               countsTowardBudget: true, guidance: "")
        let catalog = CategoryCatalog(custom: [gym])
        #expect(catalog.all.count == SpendingCategory.allCases.count + 1)
        #expect(catalog.all.last?.name == "Gym")
    }

    @Test("Every colour offered keeps white text at 4.5:1")
    func coloursPass() {
        let white = WallpaperWash.RGB(hex: 0xFFFFFF)
        for hex in CategoryCatalog.customColors + CategoryCatalog.builtIns.map(\.colorHex) {
            #expect(WallpaperWash.contrast(white, WallpaperWash.RGB(hex: hex)) >= 4.5)
        }
    }
}

struct CategoryNameCheckTests {
    @Test("Names must be new, not empty and not too long")
    func problems() {
        let existing = ["Food & Drink", "Gym"]
        #expect(CategoryNameCheck.problem(with: "  ", existing: existing) == .empty)
        #expect(CategoryNameCheck.problem(with: "gym", existing: existing) == .taken)
        #expect(CategoryNameCheck.problem(with: "food & drink ", existing: existing) == .taken)
        #expect(CategoryNameCheck.problem(with: String(repeating: "a", count: 25), existing: existing) == .tooLong)
        #expect(CategoryNameCheck.problem(with: "Pets", existing: existing) == nil)
    }
}

@MainActor
struct CategoryEditorTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private var editor: CategoryEditor { CategoryEditor(context: context) }

    init() throws { container = try SharedModelContainer.inMemory() }

    @Test("Creating trims the name and refuses a built-in's name")
    func create() throws {
        let gym = try editor.create(name: "  Gym ", systemImage: "dumbbell", colorHex: 0xB0397A, countsTowardBudget: true)
        #expect(gym.name == "Gym")
        #expect(throws: CategoryEditor.InvalidName.self) {
            try editor.create(name: "groceries", systemImage: "cart", colorHex: 0x1E7A4C, countsTowardBudget: true)
        }
    }

    @Test("Deleting moves its transactions and recurring payments to Other and drops its rules")
    func delete() throws {
        let pets = try editor.create(name: "Pets", systemImage: "pawprint", colorHex: 0x86652A, countsTowardBudget: false)
        let vet = Transaction(merchant: "City Vet", amountCents: 9_000, date: .now, source: .applePay, needsReview: false)
        vet.category = pets.categoryID
        let pending = Transaction(merchant: "Petbarn", amountCents: 4_000, date: .now, source: .applePay, needsReview: true)
        pending.suggestedCategory = pets.categoryID
        let insurance = RecurringPayment(name: "Pet insurance", amountCents: 3_000, frequency: .monthly,
                                         category: pets.categoryID, firstDueDate: .now)
        context.insert(vet)
        context.insert(pending)
        context.insert(insurance)
        context.insert(MerchantRule(merchantKey: "city vet", category: pets.categoryID))
        try context.save()

        #expect(try editor.transactionCount(for: pets) == 1)
        try editor.delete(pets)

        #expect(vet.category == .other)
        #expect(pending.suggestedCategory == nil)
        #expect(insurance.category == .other)
        #expect(try context.fetch(FetchDescriptor<MerchantRule>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<CustomCategory>()).isEmpty)
    }

    @Test("A custom category kept out of the budget doesn't count")
    func outOfBudget() throws {
        let pets = try editor.create(name: "Pets", systemImage: "pawprint", colorHex: 0x86652A, countsTowardBudget: false)
        let vet = Transaction(merchant: "City Vet", amountCents: 9_000, date: .now, source: .applePay, needsReview: false)
        vet.category = pets.categoryID
        let catalog = CategoryCatalog(try context.fetch(FetchDescriptor<CustomCategory>()))
        let summary = BudgetCalculator.summary(entries: [vet.budgetEntry(catalog)], budgetCents: 85_000, now: .now)
        #expect(summary.spentCents == 0)
    }

    @Test("The AI is offered the user's own categories too")
    func offeredToAI() async throws {
        try editor.create(name: "Gym", systemImage: "dumbbell", colorHex: 0xB0397A, countsTowardBudget: true)
        context.insert(Transaction(merchant: "ANYTIME FITNESS", amountCents: 2_000, date: .now, source: .applePay, needsReview: true))
        try context.save()
        let fake = FakeSuggester(answer: nil)
        try await CategorySuggestionRefresher(context: context, suggester: fake).run()
        #expect(fake.offeredCategories.contains { $0.name == "Gym" })
    }

    @Test("Only offered categories are accepted from the AI's reply")
    func parsesOnlyOffered() throws {
        let gym = CategoryInfo(id: .custom(UUID()), name: "Gym", systemImage: "dumbbell", colorHex: 0xB0397A,
                               countsTowardBudget: true, guidance: "")
        let categories = CategoryCatalog.builtIns + [gym]
        let text = #"{"suggestions":[{"index":0,"category":"\#(gym.id.rawValue)"},{"index":1,"category":"custom:not-real"}]}"#
        let body: [String: Any] = ["stop_reason": "end_turn", "content": [["type": "text", "text": text]]]
        let data = try JSONSerialization.data(withJSONObject: body)
        let result = try ClaudeCategoryAPI.parseSuggestions(from: data, merchantCount: 2, categories: categories)
        #expect(result == [gym.id, nil])
    }
}

struct OnboardingGateTests {
    @Test("Only brand-new users see the setup")
    func gate() {
        #expect(OnboardingGate.shouldShow(completed: false, transactionCount: 0))
        #expect(!OnboardingGate.shouldShow(completed: false, transactionCount: 12)) // existing user after an update
        #expect(!OnboardingGate.shouldShow(completed: true, transactionCount: 0))
    }

    @Test("Daily figure is the weekly budget over 7 days, rounded down")
    func daily() {
        #expect(OnboardingGate.dailyCents(weeklyCents: 85_000) == 12_142)
        #expect(OnboardingGate.dailyCents(weeklyCents: 0) == 0)
    }
}

struct AppIconChoiceTests {
    @Test("Happy is the main icon; the others match their icon set names")
    func names() {
        #expect(AppIconChoice.happy.alternateIconName == nil)
        #expect(AppIconChoice.allCases.compactMap(\.alternateIconName) == ["AppIcon-Unsure", "AppIcon-Sad", "AppIcon-Angry", "AppIcon-Drained"])
    }

    @Test("The current icon is found from its name; unknown names fall back to Happy")
    func lookup() {
        #expect(AppIconChoice(alternateIconName: "AppIcon-Sad") == .sad)
        #expect(AppIconChoice(alternateIconName: nil) == .happy)
        #expect(AppIconChoice(alternateIconName: "Something") == .happy)
    }
}
