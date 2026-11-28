import Foundation
import SwiftData

/// A screenshot that has already been looked at, by content hash, so it is
/// never processed twice. The image itself is never stored.
@Model
final class ProcessedScreenshot {
    @Attribute(.unique) var contentHash: String
    var processedAt: Date

    init(contentHash: String, processedAt: Date = .now) {
        self.contentHash = contentHash
        self.processedAt = processedAt
    }
}
