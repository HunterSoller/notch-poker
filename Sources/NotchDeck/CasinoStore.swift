import SwiftUI

enum CasinoGame: String, CaseIterable, Identifiable {
    case holdem
    case slots
    case blackjack
    case dice
    case mines
    case hilo
    case crash
    case limbo
    case roulette
    case keno
    case plinko
    case towers
    case pump

    var id: String { rawValue }

    var title: String {
        switch self {
        case .holdem: return "Hold'em"
        case .slots: return "Slots"
        case .blackjack: return "21"
        case .dice: return "Dice"
        case .mines: return "Mines"
        case .hilo: return "Hi-Lo"
        case .crash: return "Crash"
        case .limbo: return "Limbo"
        case .roulette: return "Wheel"
        case .keno: return "Keno"
        case .plinko: return "Plinko"
        case .towers: return "Towers"
        case .pump: return "Pump"
        }
    }

    var emoji: String {
        switch self {
        case .holdem: return "♠️"
        case .slots: return "🎰"
        case .blackjack: return "🃏"
        case .dice: return "🎲"
        case .mines: return "💣"
        case .hilo: return "🔼"
        case .crash: return "🚀"
        case .limbo: return "⚡️"
        case .roulette: return "🎯"
        case .keno: return "🔢"
        case .plinko: return "⚪️"
        case .towers: return "🏰"
        case .pump: return "🎈"
        }
    }

    var unlockCost: Int {
        switch self {
        case .holdem: return 0
        case .slots: return 0
        case .blackjack: return 350
        case .dice: return 450
        case .mines: return 600
        case .hilo: return 800
        case .crash: return 1000
        case .limbo: return 1250
        case .roulette: return 1600
        case .keno: return 1850
        case .plinko: return 2400
        case .towers: return 2800
        case .pump: return 3600
        }
    }

    var pitch: String {
        switch self {
        case .holdem: return "1v1 Texas Hold'em vs. 4 rivals"
        case .slots: return "Fast 3-reel turbo slots · up to 25×!"
        case .blackjack: return "Beat the dealer to 21 · 3:2 natural pay"
        case .dice: return "Slide your odds · roll up to 49×!"
        case .mines: return "Dodge bombs on a 4×4 grid · huge mults!"
        case .hilo: return "Guess higher/lower · chain huge streaks!"
        case .crash: return "Cash out before the rocket blows up!"
        case .limbo: return "Pick any target multiplier · up to 100×!"
        case .roulette: return "Spin colors, odds, or lucky green 0!"
        case .keno: return "Pick 5 lucky tiles · hit up to 120×!"
        case .plinko: return "Bounce balls down pegs into 12× buckets!"
        case .towers: return "Climb 5 floors · up to 195× on Hard!"
        case .pump: return "Inflate the balloon for huge mults — don't pop!"
        }
    }

    var accent: Color {
        switch self {
        case .holdem: return Theme.chipsBlue
        case .slots: return Theme.holdAmber
        case .blackjack: return Theme.drawMint
        case .dice: return Color(red: 0.25, green: 0.78, blue: 0.98)
        case .mines: return Theme.multCoral
        case .hilo: return Color(red: 0.99, green: 0.62, blue: 0.20)
        case .crash: return Theme.charmViolet
        case .limbo: return Color(red: 0.95, green: 0.85, blue: 0.24)
        case .roulette: return Color(red: 0.98, green: 0.48, blue: 0.24)
        case .keno: return Color(red: 0.42, green: 0.88, blue: 0.62)
        case .plinko: return Color(red: 0.32, green: 0.84, blue: 0.98)
        case .towers: return Color(red: 0.76, green: 0.56, blue: 1.0)
        case .pump: return Color(red: 1.0, green: 0.38, blue: 0.56)
        }
    }
}

/// Shared persistent bankroll, streaks, unlocks, and bet sizing across all 13 Notch Casino games.
@MainActor
final class CasinoStore: ObservableObject {
    @Published var bankroll: Int {
        didSet { UserDefaults.standard.set(bankroll, forKey: Self.bankrollKey) }
    }
    @Published var unlockedRaw: Set<String> {
        didSet { UserDefaults.standard.set(Array(unlockedRaw), forKey: Self.unlocksKey) }
    }
    @Published var activeGame: CasinoGame = .holdem
    @Published var showGrid: Bool = true
    @Published var showPushUpBailout: Bool = false
    @Published var pendingUnlockGame: CasinoGame? = nil
    @Published var betAmount: Int = 25
    @Published var streak: Int = 0
    @Published var lastFlash: String? = nil
    @Published var lastFlashPositive: Bool = true
    @Published var biggestWin: Int {
        didSet { UserDefaults.standard.set(biggestWin, forKey: Self.biggestKey) }
    }
    @Published var totalPushUps: Int {
        didSet { UserDefaults.standard.set(totalPushUps, forKey: Self.pushUpsKey) }
    }
    @Published var totalBusts: Int {
        didSet { UserDefaults.standard.set(totalBusts, forKey: Self.bustsKey) }
    }

    static let betPresets = [10, 25, 50, 100, 250]

    private static let bankrollKey = "notchcasino.bankroll"
    private static let unlocksKey = "notchcasino.unlocked"
    private static let biggestKey = "notchcasino.biggestWin"
    private static let pushUpsKey = "notchcasino.pushups"
    private static let bustsKey = "notchcasino.busts"
    private var flashWork: DispatchWorkItem?

    init() {
        let savedBank = UserDefaults.standard.object(forKey: Self.bankrollKey) as? Int
        self.bankroll = savedBank ?? 400
        let savedUnlocks = UserDefaults.standard.stringArray(forKey: Self.unlocksKey) ?? []
        var initial = Set(savedUnlocks)
        initial.insert(CasinoGame.holdem.rawValue)
        initial.insert(CasinoGame.slots.rawValue)
        self.unlockedRaw = initial
        self.biggestWin = UserDefaults.standard.integer(forKey: Self.biggestKey)
        self.totalPushUps = UserDefaults.standard.integer(forKey: Self.pushUpsKey)
        self.totalBusts = UserDefaults.standard.integer(forKey: Self.bustsKey)
    }

    var isBroke: Bool {
        bankroll < 10
    }

    var unlockedCount: Int {
        CasinoGame.allCases.filter { isUnlocked($0) }.count
    }

    func isUnlocked(_ game: CasinoGame) -> Bool {
        game.unlockCost == 0 || unlockedRaw.contains(game.rawValue)
    }

    func canUnlock(_ game: CasinoGame) -> Bool {
        !isUnlocked(game) && bankroll >= game.unlockCost
    }

    func selectGame(_ game: CasinoGame) {
        if isBroke {
            showPushUpBailout = true
            SoundEngine.shared.playBust()
            return
        }
        if isUnlocked(game) {
            pendingUnlockGame = nil
            showGrid = false
            showPushUpBailout = false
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

    func openGrid() {
        pendingUnlockGame = nil
        showPushUpBailout = false
        SoundEngine.shared.playCardHold(held: false)
        withAnimation(.spring(response: 0.22, dampingFraction: 0.8)) {
            showGrid = true
        }
    }

    func openPushUpBailout() {
        pendingUnlockGame = nil
        showGrid = false
        withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
            showPushUpBailout = true
        }
    }

    func unlock(_ game: CasinoGame) -> Bool {
        guard !isUnlocked(game), bankroll >= game.unlockCost else { return false }
        bankroll -= game.unlockCost
        unlockedRaw.insert(game.rawValue)
        pendingUnlockGame = nil
        showGrid = false
        activeGame = game
        SoundEngine.shared.playUnlockFanfare()
        showFlash("Unlocked \(game.title)!", positive: true)
        return true
    }

    @discardableResult
    func spendBet(_ amount: Int? = nil) -> Int? {
        guard !isBroke else {
            openPushUpBailout()
            return nil
        }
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
        if bankroll < 10 {
            totalBusts += 1
            showFlash("BROKE! DO 10 PUSH-UPS", positive: false)
        }
    }

    func completePushUpBailout(reps: Int, payout: Int) {
        totalPushUps += reps
        bankroll += payout
        showPushUpBailout = false
        showGrid = true
        SoundEngine.shared.playUnlockFanfare()
        showFlash("💪 \(reps) → +$\(payout)!", positive: true)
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
