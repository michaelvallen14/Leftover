import AppIntents
import SwiftData
import SwiftUI

/// "Hey Siri, how much is left in Leftover?" Answers out loud and shows
/// Lefty with the number, without opening the app.
struct MoneyLeftIntent: AppIntent {
    static let title: LocalizedStringResource = "Money Left This Week"
    static let description = IntentDescription("Tells you how much of this week's budget is left, and per day.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let summary = BudgetQuestions.thisWeek()
        return .result(
            dialog: IntentDialog(stringLiteral: SiriAnswers.left(summary)),
            view: BudgetSnippet(summary: summary)
        )
    }
}

/// "Hey Siri, how much did I spend on food in Leftover?"
struct CategorySpendIntent: AppIntent {
    static let title: LocalizedStringResource = "Spending in a Category"
    static let description = IntentDescription("Tells you how much you've spent in one category this week.")

    @Parameter(title: "Category", requestValueDialog: "Which category?")
    var category: CategoryEntity

    static var parameterSummary: some ParameterSummary {
        Summary("How much did I spend on \(\.$category) this week")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = SharedModelContainer.shared.mainContext
        let catalog = BudgetQuestions.catalog(context)
        let id = CategoryID(rawValue: category.id)
        let weekStart = BudgetWeek(containing: .now).start
        let transactions = (try? context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.date >= weekStart }))) ?? []
        let cents = SiriAnswers.categoryCents(transactions.map { $0.budgetEntry(catalog) }, category: id, now: .now)
        let info = catalog.info(for: id)
        return .result(dialog: IntentDialog(stringLiteral: SiriAnswers.spent(
            categoryName: info.name, cents: cents, countsTowardBudget: info.countsTowardBudget
        )))
    }
}

/// A spending category Siri can name: the built-in ones plus your own.
struct CategoryEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static let defaultQuery = CategoryEntityQuery()

    /// `CategoryID.rawValue`.
    let id: String
    let name: String
    let systemImage: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: systemImage))
    }

    init(_ info: CategoryInfo) {
        id = info.id.rawValue
        name = info.name
        systemImage = info.systemImage
    }
}

struct CategoryEntityQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [CategoryEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [CategoryEntity] {
        all()
    }

    /// "food" finds Food & Drink; "bills" finds Rent & Bills.
    @MainActor
    func entities(matching string: String) async throws -> [CategoryEntity] {
        all().filter { CategoryMatch.matches($0.name, spoken: string) }
    }

    @MainActor
    private func all() -> [CategoryEntity] {
        BudgetQuestions.catalog(SharedModelContainer.shared.mainContext).all.map(CategoryEntity.init)
    }
}

/// Matching what someone said to a category name.
nonisolated enum CategoryMatch {
    static func matches(_ name: String, spoken: String) -> Bool {
        let words = { (text: String) in
            Set(text.lowercased().split { !$0.isLetter }.map(String.init).filter { $0 != "and" })
        }
        let said = words(spoken)
        guard !said.isEmpty else { return false }
        let nameWords = words(name)
        // Same word, or nearly ("grocery" / "groceries", "drink" / "drinks").
        return nameWords.contains { word in
            said.contains { spoken in
                let shared = zip(word, spoken).prefix { $0 == $1 }.count
                return word == spoken || shared >= max(4, min(word.count, spoken.count) - 2)
            }
        }
    }
}

/// Shared look-ups for the budget questions.
@MainActor
enum BudgetQuestions {
    static func catalog(_ context: ModelContext) -> CategoryCatalog {
        CategoryCatalog((try? context.fetch(FetchDescriptor<CustomCategory>())) ?? [])
    }

    static func thisWeek(now: Date = .now) -> BudgetSummary {
        let context = SharedModelContainer.shared.mainContext
        let weekStart = BudgetWeek(containing: now).start
        let transactions = (try? context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.date >= weekStart }))) ?? []
        return BudgetCalculator.summary(
            entries: transactions.map { $0.budgetEntry(catalog(context)) },
            budgetCents: AppSettings.weeklyBudgetCents,
            now: now
        )
    }
}

/// Shown under Siri's answer: Lefty in this week's mood and what's left.
struct BudgetSnippet: View {
    let summary: BudgetSummary

    var body: some View {
        HStack(spacing: 16) {
            AvatarView(mood: AvatarMood(fractionUsed: summary.fractionUsed), size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(summary.remainingCents < 0 ? "Over budget" : "Left this week")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(MoneyFormatter.wholeDollars(cents: abs(summary.remainingCents)))
                    .font(.system(.largeTitle, design: .rounded, weight: .light).monospacedDigit())
                if summary.remainingCents > 0, summary.daysLeft > 1 {
                    Text("\(MoneyFormatter.wholeDollars(cents: SiriAnswers.wholeDollarsDown(summary.dailyAllowanceCents))) a day · \(summary.daysLeft) days to go")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
    }
}
