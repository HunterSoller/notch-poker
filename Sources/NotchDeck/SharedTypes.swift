import SwiftUI

/// Floating pop-up sticker ("+10", "+3M", "×2!") shown during playful score cascades.
struct ScorePop: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let color: Color
    let slotIndex: Int // 0..4 for cards, -1 for center banner
}

/// Persistent high-score helper for Notch Poker.
enum PokerStats {
    private static let key = "notchdeck.poker.best"

    static var bestScore: Int {
        UserDefaults.standard.integer(forKey: key)
    }

    static func record(score: Int) {
        if score > bestScore {
            UserDefaults.standard.set(score, forKey: key)
        }
    }
}
