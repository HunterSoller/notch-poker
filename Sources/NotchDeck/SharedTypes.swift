import SwiftUI

/// Persistent stats for 1v1 Heads-Up Notch Poker.
enum PokerStats {
    private static let winsKey = "notchdeck.holdem.wins"
    private static let handsKey = "notchdeck.holdem.hands"

    static var matchesWon: Int {
        UserDefaults.standard.integer(forKey: winsKey)
    }

    static var handsWon: Int {
        UserDefaults.standard.integer(forKey: handsKey)
    }

    static func recordHandWin() {
        UserDefaults.standard.set(handsWon + 1, forKey: handsKey)
    }

    static func recordMatchWin() {
        UserDefaults.standard.set(matchesWon + 1, forKey: winsKey)
    }
}
