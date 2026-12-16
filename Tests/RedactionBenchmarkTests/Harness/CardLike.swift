// Copyright (c) 2026 Vineet Bhatt
// The card-like share (PROTOCOL.md, owner decision 3 of 2026-12-16): card-like rows over all card rows of the
// POL-CARD-ROW-LIKE and ORD-CARD-ROW items, and the exact card-like share of rows of four random groups. Card rows
// and the card acceptance are the generator's (TEMPLATE_FORMAT.md, item check 4), so the two cannot drift apart.

enum CardLike {
    /// The categories whose items the corpus share counts.
    static let categories = ["POL-CARD-ROW-LIKE", "ORD-CARD-ROW"]

    /// Card-like rows and all card rows over the items of `categories`, each line of an item read on its own
    /// through `ItemChecks.cardRows`. A row is card-like when `Checksums.isPaymentCard` accepts it. This share is
    /// set by the templates written, and is not comparable with docs/CAPTURE.md's "about 3 %".
    static func corpusShare(_ items: [(category: String, text: String)]) -> (cardLike: Int, rows: Int) {
        var cardLike = 0
        var rows = 0
        for item in items where isCounted(item.category) {
            let lines = item.text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false)
            for line in lines {
                for row in ItemChecks.cardRows(Array(line)) {
                    rows += 1
                    if Checksums.isPaymentCard(row) {
                        cardLike += 1
                    }
                }
            }
        }
        return (cardLike, rows)
    }

    /// The number of first groups from 0000 to 9999 for which a 16-digit number starting with that group matches
    /// the card network table. The table reads at most the first 4 digits, so the other 12 do not matter, and the
    /// Luhn check passes exactly 1 last digit in 10: the exact share of rows of four random groups is this count over
    /// 100,000, ignoring the 10 rows of one repeated digit, which `isPaymentCard` rejects.
    static func exactShareCount() -> Int {
        var count = 0
        for first in 0...9_999 {
            let group = [first / 1_000, first / 100 % 10, first / 10 % 10, first % 10]
            if Checksums.matchesCardNetwork(group + [Int](repeating: 0, count: 12)) {
                count += 1
            }
        }
        return count
    }

    private static func isCounted(_ category: String) -> Bool {
        categories.contains { $0.unicodeScalars.elementsEqual(category.unicodeScalars) }
    }
}
