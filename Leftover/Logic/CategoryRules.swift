import Foundation

/// Rule-based categorisation, checked before any AI suggestion.
///
/// 1. Rules the user confirmed (exact merchant key match) win.
/// 2. Otherwise a small built-in list of well-known Australian merchants,
///    matched on whole words ("uber eats" is checked before "uber").
nonisolated struct CategoryRules {
    let userRules: [String: CategoryID]

    init(userRules: [String: CategoryID] = [:]) {
        self.userRules = userRules
    }

    func match(_ merchant: String) -> CategoryID? {
        let key = MerchantKey.make(merchant)
        guard !key.isEmpty else { return nil }
        if let confirmed = userRules[key] { return confirmed }

        let paddedKey = " \(key) "
        return Self.builtIn.first { paddedKey.contains(" \($0.keyword) ") }.map { CategoryID($0.category) }
    }

    /// Longest keywords first so the more specific one wins.
    static let builtIn: [(keyword: String, category: SpendingCategory)] = {
        let table: [SpendingCategory: [String]] = [
            .groceries: ["coles", "woolworths", "woolies", "aldi", "iga", "costco", "harris farm"],
            .foodAndDrink: ["uber eats", "menulog", "doordash", "mcdonalds", "mcdonald", "kfc",
                            "hungry jacks", "guzman y gomez", "grill d", "starbucks", "gong cha",
                            "dominos", "nandos", "subway", "zambrero", "hungrypanda", "hungry panda"],
            .transport: ["uber", "didi", "myki", "opal", "ptv", "translink", "ampol", "caltex",
                         "bp", "shell", "secure parking", "wilson parking", "linkt", "citylink"],
            .shopping: ["kmart", "target", "big w", "jb hi fi", "officeworks", "bunnings",
                        "uniqlo", "amazon", "ikea", "myer", "david jones"],
            .entertainment: ["hoyts", "village cinemas", "event cinemas", "ticketek",
                             "ticketmaster", "steam", "playstation"],
            .subscriptions: ["netflix", "spotify", "disney plus", "stan", "youtube premium",
                             "icloud", "apple com bill", "chatgpt", "claude ai"],
            .health: ["chemist warehouse", "priceline", "terrywhite", "terry white"],
            .rentAndBills: ["agl", "origin energy", "energyaustralia", "energy australia",
                            "telstra", "optus", "vodafone", "aussie broadband", "tpg"],
        ]
        return table
            .flatMap { category, keywords in keywords.map { (keyword: $0, category: category) } }
            .sorted { ($0.keyword.count, $1.keyword) > ($1.keyword.count, $0.keyword) }
    }()
}
