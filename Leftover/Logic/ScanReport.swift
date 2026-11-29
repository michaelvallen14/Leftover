import Foundation

/// What Scan Screenshots says when it finishes, so it's never silent.
nonisolated enum ScanReport {
    static func message(for summary: ScreenshotScanner.Summary, screenshotCount: Int) -> String {
        if summary.added > 0 {
            return summary.added == 1
                ? "Added 1 transfer to Leftover. Check it under Transactions › To review."
                : "Added \(summary.added) transfers to Leftover. Check them under Transactions › To review."
        }
        guard screenshotCount > 0 else {
            return "Leftover didn't get any screenshots. In the automation, put Get Latest Screenshots right before Scan Screenshots."
        }
        var reasons: [String] = []
        if summary.notTransfers > 0 { reasons.append("\(summary.notTransfers) \(be(summary.notTransfers, "isn't a", "aren't")) Revolut or CommBank transfer confirmation\(summary.notTransfers == 1 ? "" : "s")") }
        if summary.alreadySeen > 0 { reasons.append("\(summary.alreadySeen) \(be(summary.alreadySeen, "was", "were")) already scanned") }
        if summary.tooOld > 0 { reasons.append("\(summary.tooOld) \(be(summary.tooOld, "is", "are")) older than 2 days") }
        if summary.duplicates > 0 { reasons.append("\(summary.duplicates) \(be(summary.duplicates, "is", "are")) already logged") }
        if summary.unreadable > 0 { reasons.append("\(summary.unreadable) couldn't be read") }
        let screenshots = screenshotCount == 1 ? "1 screenshot" : "\(screenshotCount) screenshots"
        guard !reasons.isEmpty else { return "No new transfers in \(screenshots)." }
        return "No new transfers in \(screenshots): " + reasons.joined(separator: ", ") + "."
    }

    private static func be(_ count: Int, _ one: String, _ many: String) -> String { count == 1 ? one : many }
}
