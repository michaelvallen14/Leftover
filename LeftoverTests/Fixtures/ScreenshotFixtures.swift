import Foundation

/// Text recognised by Apple Vision from real Revolut and CommBank screenshots.
/// Names, PayIDs and receipt numbers are replaced with made-up ones; the
/// layout, recognition glitches ("PayIDR", "oll", "ą |") and line breaks
/// are exactly as Vision returned them. The images are not in the repo.
enum ScreenshotFixtures {

    /// CommBank's screen straight after paying ("Paid $…" / "to …"), as
    /// Vision read it on 30 Nov 2026 at 11:17. Lower-case payee, BSB and
    /// account under it, and the payee repeated in the "Add to Siri" text.
    static let commBankPaid = """
    11:17
    Receipt
    Share
    Paid $180.00
    to sunny days florist
    062000 12345678
    Receipt no: N700000000003
    From
    Everyday
    (062-000 1111 2222)
    Description
    Lol
    Transaction Date
    30 Nov 2026 11:17 AM (Syd/Melb time)
    We'll send this payment immediately.
    Add to Siri so you can ask to pay sunny days
    florist
    Add to Siri
    """

    /// CommBank receipt whose payee wraps onto a second line. Taken 29 Nov 2026 00:36.
    static let commBankBusiness = """
    12:36 1
    oll
    <
    Payment to GOLDEN LOTUS MAHJONG
    PTY LTD
    -$18.00
    Sat 28 Nov 2026, 11:25 PM (Syd/Melb time)
    Sent through Osko
    Receipt number: N500000000001
    Payment details
    Description
    Lol
    PayID
    goldenlotus@example.com
    Spend details
    Uncategorised
    Change
    """

    /// CommBank receipt to a person, with a recognition glitch ("PayIDR").
    static let commBankPerson = """
    12:36
    •il
    Payment to Sam Taylor
    -$27.50
    Sat 28 Nov 2026, 05:24 PM (Syd/Melb time)
    Sent through Osko
    Receipt number: N500000000002
    Payment details
    Description
    Lol
    PayIDR
    +61-400000000
    Spend details
    Uncategorised
    Change
    """

    /// Revolut transfer: initials badge above the name, no year in the date. Taken 29 Nov 2026 00:38.
    static let revolutWholeDollars = """
    12:38
    ą |
    X
    JN
    J NGUYEN
    -$21
    23 Nov, 3:26 pm
    → Send again
    • Schedule
    Split bill
    Description
    Sent from Revolut
    Transfer completed
    •
    •
    Verified by Revolut
    23 Nov at 3:26 pm
    Sent to recipient's bank
    23 Nov at 3:26 pm
    Ü Share
    Received by recipient's bank
    23 Nov at 3:26 pm • It may take additional
    time to credit recipient's account. Learn
    more
    From
    R Personal • AUD
    """

    static let revolutMorning = """
    12:38
    ••/ 9
    AP
    →
    A PATEL
    -$28
    23 Nov, 11:58 am
    → Send again
    • Schedule
    Split bill
    Description
    Sent from Revolut
    Transfer completed
    •
    •
    Verified by Revolut
    23 Nov at 11:58 am
    Sent to recipient's bank
    23 Nov at 11:58 am
    Ü Share
    Received by recipient's bank
    23 Nov at 11:58 am • It may take additional
    time to credit recipient's account. Learn
    more
    From
    R Personal • AUD
    """

    /// Revolut transaction history: not a transfer confirmation, includes incoming money.
    static let revolutHistoryList = """
    12:36
    | ą
    $28.37
    Current balance
    Search
    Yesterday
    -$22.06
    -$10.49
    YouTube
    8:52pm
    Clear to Work
    8:17 pm
    -$45.90
    AK
    ALEX KIM
    8:16pm
    Lol
    +$50
    coles
    Coles
    6:48pm
    -$3.50
    bet
    365
    bet365
    11:12 am
    -$10
    Uber
    Uber
    6:48 am
    -$17.63
    """

    static func lines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
    }
}
