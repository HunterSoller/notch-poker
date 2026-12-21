import SwiftUI

enum CasinoGame: String, CaseIterable, Identifiable {
    case holdem
    case slots
    case blackjack
    case mines
    case crash
    case roulette
    case plinko

    var id: String { rawValue }

    var title: String {
        switch self {
        case .holdem: return "Hold'em"
        case .slots: return "Slots"
        case .blackjack: return "21"
        case .mines: return "Mines"
        case .crash: return "Crash"
        case .roulette: return "Wheel"
        case .plinko: return "Plinko"
        }
    }

    var emoji: String {
        switch self {
        case .holdem: return "♠️"
        case .slots: return "🎰"
        case .blackjack: return "🃏"
        case .mines: return "💣"
        case .crash: return "🚀"
        case .roulette: return "🎯"
        case .plinko: return "⚪️"
        }
    }

    var unlockCost: Int {
        switch self {
        case .holdem: return 0
        case .slots: return 0
        case .blackjack: return 350
        case .mines: return 600
        case .crash: return 1000
        case .roulette: return 1600
        case .plinko: return 2400
        }
    }

    var pitch: String {
        switch self {
        case .holdem: return "1v1 Texas Hold'em vs. 4 rivals"
        case .slots: return "Fast 3-reel turbo slots · up to 25×!"
        case .blackjack: return "Beat the dealer to 21 · 3:2 natural pay"
        case .mines: return "Dodge bombs on a 4×4 grid · huge mults!"
        case .crash: return "Cash out before the rocket blows up!"
        case .roulette: return "Spin colors, thirds, or lucky green 0!"
        case .plinko: return "Bounce balls down pegs into 12× buckets!"
        }
    }

    var accent: Color {
        switch self {
        case .holdem: return Theme.chipsBlue
        case .slots: return Theme.holdAmber
        case .blackjack: return Theme.drawMint
        case .mines: return Theme.multCoral
        case .crash: return Theme.charmViolet
        case .roulette: return Color(red: 0.98, green: 0.48, blue: 0.24)
        case .plinko: return Color(red: 0.32, green: 0.84, blue: 0.98)
        }
    }
}

/// Shared persistent bankroll, streaks, unlocks, and bet sizing across all 7 Notch Casino games.
@MainActor
final class CasinoStore: ObservableObject {
    @Published var bankroll: Int {
        didSet { UserDefaults.standard.set(bankroll, forKey: Self.bankrollKey) }
    }
    @Published var unlockedRaw: Set<String> {
        didSet { UserDefaults.standard.set(Array(unlockedRaw), forKey: Self.unlocksKey) }
    }
    @Published var activeGame: CasinoGame = .holdem
    @Published var pendingUnlockGame: CasinoGame? = nil
    @Published var betAmount: Int = 25
    @Published var streak: Int = 0
    @Published var lastFlash: String? = nil
    @Published var lastFlashPositive: Bool = true
    @Published var biggestWin: Int {
        didSet { UserDefaults.standard.set(biggestWin, forKey: Self.biggestKey) }
    }

    static let betPresets = [10, 25, 50, 100, 250]

    private static let bankrollKey = "notchcasino.bankroll"
    private static let unlocksKey = "notchcasino.unlocked"
    private static let biggestKey = "notchcasino.biggestWin"

    private var flashWork: DispatchWorkItem?

    init() {
        let savedBank = UserDefaults.standard.object(forKey: Self.bankrollKey) as? Int
        self.bankroll = savedBank ?? 500
        let savedUnlocks = UserDefaults.standard.stringArray(forKey: Self.unlocksKey) ?? []
        var initial = Set(savedUnlocks)
        initial.insert(CasinoGame.holdem.rawValue)
        initial.insert(CasinoGame.slots.rawValue)
        self.unlockedRaw = initial
        self.biggestWin = UserDefaults.standard.integer(forKey: Self.biggestKey)
    }

    func isUnlocked(_ game: CasinoGame) -> Bool {
        game.unlockCost == 0 || unlockedRaw.contains(game.rawValue)
    }

    func canUnlock(_ game: CasinoGame) -> Bool {
        !isUnlocked(game) && bankroll >= game.unlockCost
    }

    func selectGame(_ game: CasinoGame) {
        if isUnlocked(game) {
            pendingUnlockGame = nil
            SoundEngine.shared.playCardHold(held: true)
            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                activeGame = game
            }
        } else {
            SoundEngine.shared.playCardHold(held: false)
            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                pendingUnlockGame = game
            }
        }
    }

    func unlock(_ game: CasinoGame) -> Bool {
        guard !isUnlocked(game), bankroll >= game.unlockCost else { return false }
        bankroll -= game.unlockCost
        unlockedRaw.insert(game.rawValue)
        pendingUnlockGame = nil
        activeGame = game
        SoundEngine.shared.playUnlockFanfare()
        showFlash("Unlocked \(game.title)!", positive: true)
        return true
    }

    @discardableResult
    func spendBet(_ amount: Int? = nil) -> Int? {
        let w = min(amount ?? betAmount, bankroll)
        guard w > 0 else { return nil }
        bankroll -= w
        return w
    }

    func awardWin(_ payout: Int, netLabel: String? = nil) {
        guard payout > 0 else {
            streak = 0
            return
        }
        bankroll += payout
        streak += 1
        if payout > biggestWin {
            biggestWin = payout
        }
        showFlash(netLabel ?? "+$\(payout)", positive: true)
    }

    func registerLoss(amount: Int) {
        streak = 0
        if amount > 0 {
            showFlash("-$\(amount)", positive: false)
        }
    }

    func claimBailout() {
        guard bankroll < 10 else { return }
        bankroll += 250
        SoundEngine.shared.playCashOut()
        showFlash("+$250 Refill", positive: true)
    }

    func showFlash(_ text: String, positive: Bool) {
        flashWork?.cancel()
        lastFlashPositive = positive
        withAnimation(.spring(response: 0.20, dampingFraction: 0.72)) {
            lastFlash = text
        }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                withAnimation(.easeOut(duration: 0.2)) {
                    self?.lastFlash = nil
                }
            }
        }
        flashWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35, execute: work)
    }
}
