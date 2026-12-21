import SwiftUI

/// Memorable rival opponents for the 1v1 Heads-Up knockout ladder.
struct RivalProfile: Identifiable, Equatable {
    let id: Int
    let name: String
    let title: String
    let emoji: String
    let startingChips: Int
    let accent: Color
    let aggression: Double   // likelihood to bet/raise strong & medium hands
    let bluffRate: Double    // likelihood to run polarized bluffs/semi-bluffs
    let discipline: Double   // how tightly rival folds junk facing big pressure

    static let ladder: [RivalProfile] = [
        RivalProfile(
            id: 0,
            name: "Milo",
            title: "Café Hustler",
            emoji: "🦊",
            startingChips: 450,
            accent: Theme.chipsBlue,
            aggression: 0.56,
            bluffRate: 0.19,
            discipline: 0.62
        ),
        RivalProfile(
            id: 1,
            name: "Nova",
            title: "Turbo Bluffer",
            emoji: "⚡️",
            startingChips: 600,
            accent: Theme.charmViolet,
            aggression: 0.72,
            bluffRate: 0.30,
            discipline: 0.70
        ),
        RivalProfile(
            id: 2,
            name: "Rook",
            title: "Silent Trapper",
            emoji: "♟️",
            startingChips: 800,
            accent: Theme.drawMint,
            aggression: 0.64,
            bluffRate: 0.22,
            discipline: 0.84
        ),
        RivalProfile(
            id: 3,
            name: "Vex",
            title: "High Roller",
            emoji: "👑",
            startingChips: 1000,
            accent: Theme.holdAmber,
            aggression: 0.80,
            bluffRate: 0.28,
            discipline: 0.88
        )
    ]
}

/// Persistent progress across the 1v1 Rival Poker ladder.
enum PokerStats {
    private static let koKey = "notchdeck.holdem.kos"
    private static let bestRivalKey = "notchdeck.holdem.bestRival"

    static var knockouts: Int {
        UserDefaults.standard.integer(forKey: koKey)
    }

    static var highestRivalCleared: Int {
        UserDefaults.standard.integer(forKey: bestRivalKey)
    }

    static func recordKnockout(rivalIndex: Int) {
        UserDefaults.standard.set(knockouts + 1, forKey: koKey)
        if rivalIndex + 1 > highestRivalCleared {
            UserDefaults.standard.set(rivalIndex + 1, forKey: bestRivalKey)
        }
    }
}
