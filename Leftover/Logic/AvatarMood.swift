import Foundation

/// The avatar's mood, from how much of the weekly budget is used.
nonisolated enum AvatarMood: String, CaseIterable, Sendable {
    case chill      // under 50%
    case alert      // 50% to under 80%
    case stressed   // 80% to 100%
    case meltdown   // over 100%, up to 130%
    case drained    // over 130%: barely alive

    init(fractionUsed: Double) {
        switch fractionUsed {
        case ..<0.5: self = .chill
        case ..<0.8: self = .alert
        case ...1.0: self = .stressed
        case ...1.3: self = .meltdown
        default: self = .drained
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
                "future you just sent a thank you note",
                "spending like a responsible adult. who knew",
                "the budget and i are on great terms",
                "plenty left. don't let it go to your head",
                "calm wallet, calm mind",
                "we're so back (financially)",
                "your savings account is blushing",
                "not a single impulse buy. icon behaviour",
                "this is what peak performance looks like",
                "the vibes are immaculate and so is the budget",
                "cruising. seatbelt on, wallet closed",
            ]
        case .alert:
            [
                "ok we're spending spending",
                "half the budget, gone. no thoughts just receipts",
                "not a crisis yet, just a little sus",
                "the bank app called. it's concerned",
                "maybe cook tonight? just a thought",
                "keeping one eye open fr",
                "hmm. that's a lot of taps",
                "we're fine. probably. let me check again",
                "halfway there and it's not even the weekend",
                "the budget is watching you. respectfully",
                "pantry check before the next takeaway?",
                "every coffee counts, just saying",
                "not judging. ok maybe a little",
                "slow down bestie, the week's still young",
                "this is your gentle reminder. gently",
                "the vibes are shifting. i can feel it",
                "spend like it's wednesday, not friday",
                "i'm not worried. i'm just raising one eyebrow",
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
                "the fridge has food. i checked",
                "this is fine. everything is fine",
                "free activities only from here on out",
                "my tears are budget friendly at least",
                "home cooked meals are a personality now",
                "we can still land this plane. probably",
                "the walk home is free, just saying",
                "almost at the limit and i'm sweating",
                "please, for me, close the delivery app",
                "every dollar left is precious now",
                "mood: counting coins under the couch",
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
                "who authorised this. oh. you did",
                "i'm not mad. i'm furious",
                "the budget said stop and we said no",
                "put the card down. slowly",
                "rent's in the room and it's not happy",
                "we've entered the red zone, bestie",
                "the bank app is screaming and so am i",
                "this is a no spend zone now. effective immediately",
                "i warned you. i literally glowed red",
                "over budget and still tapping? bold",
                "monday can't come fast enough",
            ]
        case .drained:
            [
                "i'm not dead. just financially buried",
                "tell my savings i loved them",
                "this is lefty's ghost speaking",
                "life support: activated. budget: deceased",
                "i've seen the light and it's my bank balance",
                "too broke to even be angry anymore",
                "running on fumes and regret",
                "wake me up when it's monday",
                "my last words? \"just one more coffee\"",
                "flatlining. please send home cooked meals",
                "i've accepted my fate. have you?",
                "the budget died so the purchases could live",
                "lights are on but the wallet's empty",
                "barely here. definitely broke",
                "if you tap again i'm just going to lie down",
                "rest in pieces, weekly budget",
                "fading... fading... still over budget",
                "this isn't a mood. it's an afterlife",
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
