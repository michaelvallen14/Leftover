import Foundation

/// The avatar's mood, from how much of the weekly budget is used.
nonisolated enum AvatarMood: String, CaseIterable, Sendable {
    case chill      // under 50%
    case alert      // 50% to under 80%
    case stressed   // 80% to 100%
    case meltdown   // over 100%

    init(fractionUsed: Double) {
        switch fractionUsed {
        case ..<0.5: self = .chill
        case ..<0.8: self = .alert
        case ...1.0: self = .stressed
        default: self = .meltdown
        }
    }

    /// Original captions. Rotated so the same one never shows twice in a row.
    var captions: [String] {
        switch self {
        case .chill:
            [
                "wallet's vibing. we love to see it",
                "low spend era, no notes",
                "this week is giving financially stable",
                "money's chilling and so am i",
                "budget? handled. main character energy",
                "touch grass, not your savings",
                "lowkey thriving rn",
            ]
        case .alert:
            [
                "ok we're spending spending",
                "half the budget, gone. no thoughts just receipts",
                "not a crisis yet, just a little sus",
                "the bank app called. it's concerned",
                "maybe cook tonight? just a thought",
                "keeping one eye open fr",
            ]
        case .stressed:
            [
                "it's giving instant noodles",
                "we're in our frugal arc now",
                "budget hanging on by a thread fr",
                "pls stop tapping, i'm begging",
                "deep breaths. and no takeaway",
                "running on vibes and leftover rice",
                "one more coffee and i'm calling it",
            ]
        case .meltdown:
            [
                "budget? never heard of her",
                "we're so cooked",
                "it's over. see you monday",
                "error 404: budget not found",
                "my wallet just left the group chat",
                "not me speedrunning being broke",
                "financially? devastated. emotionally? also that",
            ]
        }
    }
}

/// Picks a caption index that differs from the last one shown.
nonisolated enum CaptionPicker {
    static func nextIndex(
        count: Int,
        avoiding lastIndex: Int?,
        using generator: inout some RandomNumberGenerator
    ) -> Int {
        guard count > 1 else { return 0 }
        let choices = (0..<count).filter { $0 != lastIndex }
        return choices.randomElement(using: &generator) ?? 0
    }

    static func nextIndex(count: Int, avoiding lastIndex: Int?) -> Int {
        var generator = SystemRandomNumberGenerator()
        return nextIndex(count: count, avoiding: lastIndex, using: &generator)
    }
}
