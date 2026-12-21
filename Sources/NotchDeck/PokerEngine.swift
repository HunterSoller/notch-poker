import SwiftUI

enum CardSuit: String, CaseIterable {
    case spades = "spade"
    case hearts = "heart"
    case diamonds = "diamond"
    case clubs = "club"

    var isRed: Bool { self == .hearts || self == .diamonds }
    var color: Color { isRed ? Theme.suitRed : Theme.suitInk }

    var symbolName: String {
        switch self {
        case .spades: return "suit.spade.fill"
        case .hearts: return "suit.heart.fill"
        case .diamonds: return "suit.diamond.fill"
        case .clubs: return "suit.club.fill"
        }
    }
}

struct PlayingCard: Identifiable, Equatable {
    let id = UUID()
    let rank: Int // 2...14 (11=J, 12=Q, 13=K, 14=A)
    let suit: CardSuit

    var rankLabel: String {
        switch rank {
        case 11: return "J"
        case 12: return "Q"
        case 13: return "K"
        case 14: return "A"
        default: return "\(rank)"
        }
    }

    static func fullDeck() -> [PlayingCard] {
        var deck: [PlayingCard] = []
        for suit in CardSuit.allCases {
            for rank in 2...14 {
                deck.append(PlayingCard(rank: rank, suit: suit))
            }
        }
        return deck.shuffled()
    }
}

struct HandScore: Comparable, Equatable {
    let category: Int // 0=High Card ... 9=Royal Flush
    let kickers: [Int]
    let cardsUsed: Set<UUID>

    var shortLabel: String {
        switch category {
        case 0: return "High \(Self.rankName(kickers.first ?? 0))"
        case 1: return "Pair \(Self.rankName(kickers.first ?? 0))s"
        case 2: return "Two Pair"
        case 3: return "Trips \(Self.rankName(kickers.first ?? 0))s"
        case 4: return "Straight"
        case 5: return "Flush"
        case 6: return "Full House"
        case 7: return "Quads!"
        case 8: return "St. Flush!"
        case 9: return "Royal!"
        default: return "High"
        }
    }

    var badgeColor: Color {
        switch category {
        case 0: return Color.white.opacity(0.40)
        case 1, 2: return Theme.chipsBlue
        case 3, 4: return Theme.drawMint
        case 5, 6: return Theme.charmViolet
        case 7, 8: return Theme.holdAmber
        default: return Theme.multCoral
        }
    }

    static func < (lhs: HandScore, rhs: HandScore) -> Bool {
        if lhs.category != rhs.category { return lhs.category < rhs.category }
        let n = min(lhs.kickers.count, rhs.kickers.count)
        for i in 0..<n {
            if lhs.kickers[i] != rhs.kickers[i] {
                return lhs.kickers[i] < rhs.kickers[i]
            }
        }
        return false
    }

    static func == (lhs: HandScore, rhs: HandScore) -> Bool {
        lhs.category == rhs.category && lhs.kickers == rhs.kickers
    }

    private static func rankName(_ r: Int) -> String {
        switch r {
        case 11: return "J"
        case 12: return "Q"
        case 13: return "K"
        case 14: return "A"
        default: return "\(r)"
        }
    }
}

enum Street: Int, Equatable {
    case preflop = 0
    case flop = 1
    case turn = 2
    case river = 3
    case showdown = 4

    var label: String {
        switch self {
        case .preflop: return "PREFLOP"
        case .flop: return "FLOP"
        case .turn: return "TURN"
        case .river: return "RIVER"
        case .showdown: return "SHOWDOWN"
        }
    }
}

enum TurnOwner: Equatable {
    case player
    case rival
    case none
}

enum MatchOutcome: Equatable {
    case ongoing
    case rivalBusted       // You took all of this rival's chips — advance to next!
    case champion          // You busted the final rival (Vex)!
    case playerBusted      // You ran out of chips!
}

/// Competitive 1v1 Heads-Up Texas Hold'em Engine with a 4-Rival Knockout Ladder,
/// escalating blinds, dynamic pot-sized betting, draw-aware AI, and crisp feedback.
@MainActor
final class HoldemEngine: ObservableObject {
    @Published var rivalIndex: Int = 0
    @Published var handNumber: Int = 0
    @Published var playerChips: Int = 450
    @Published var rivalChips: Int = 450
    @Published var pot: Int = 0
    @Published var playerBet: Int = 0
    @Published var rivalBet: Int = 0
    @Published var playerIsButton: Bool = true

    // Cards
    @Published var playerHand: [PlayingCard] = []
    @Published var rivalHand: [PlayingCard] = []
    @Published var community: [PlayingCard] = []

    // Round state
    @Published var street: Street = .preflop
    @Published var turn: TurnOwner = .none
    @Published var rivalCardsRevealed: Bool = false
    @Published var winningCardIDs: Set<UUID> = []
    @Published var statusText: String = ""
    @Published var rivalActionBubble: String? = nil
    @Published var rivalHandLabel: String? = nil
    @Published var resultDelta: String? = nil
    @Published var resultDeltaPositive: Bool = true
    @Published var handEnded: Bool = false
    @Published var outcome: MatchOutcome = .ongoing
    @Published var knockouts: Int = PokerStats.knockouts
    @Published var shakeTrigger: CGFloat = 0

    // Internal betting state
    private var deck: [PlayingCard] = []
    private var actionsThisStreet: Int = 0
    private var raisesThisStreet: Int = 0
    private var rivalTask: Task<Void, Never>?
    private weak var casinoStore: CasinoStore?

    init() {
        startMatch(rivalIdx: 0, playSound: false)
    }

    func attachStore(_ store: CasinoStore) {
        self.casinoStore = store
    }

    var rival: RivalProfile {
        RivalProfile.ladder[min(max(0, rivalIndex), RivalProfile.ladder.count - 1)]
    }

    var totalTableChips: Int {
        rival.startingChips * 2
    }

    /// Blinds escalate every 4 hands to create real heads-up tournament pressure!
    var blindLevel: Int {
        max(0, (handNumber - 1) / 4)
    }

    var smallBlind: Int {
        let levels = [10, 15, 25, 40, 60, 100]
        return levels[min(blindLevel, levels.count - 1)]
    }

    var bigBlind: Int {
        smallBlind * 2
    }

    var playerToCall: Int { max(0, rivalBet - playerBet) }
    var rivalToCall: Int { max(0, playerBet - rivalBet) }

    /// Dynamic pot-relative raise sizing so raises always feel meaningful & competitive.
    var playerRaiseToTotal: Int {
        let maxTotal = playerBet + playerChips
        let minRaiseStep = max(bigBlind, playerToCall)
        let potRaise = Int((Double(pot + playerToCall) * 0.72).rounded(.toNearestOrAwayFromZero))
        let roundedPot = max(minRaiseStep, ((potRaise + 5) / 10) * 10)
        let desiredTotal = rivalBet + roundedPot
        return min(maxTotal, max(rivalBet + minRaiseStep, desiredTotal))
    }

    var canPlayerRaise: Bool {
        guard turn == .player, !handEnded, outcome == .ongoing else { return false }
        return playerChips > playerToCall && rivalChips > 0
    }

    var canPlayerAllIn: Bool {
        guard turn == .player, !handEnded, outcome == .ongoing else { return false }
        return playerChips > 0 && playerChips > playerToCall && rivalChips > 0
    }

    var playerBestHand: HandScore? {
        guard playerHand.count == 2 else { return nil }
        return Self.evaluateBest(hole: playerHand, board: community)
    }

    // MARK: - Match & Hand Lifecycle

    func startMatch(rivalIdx: Int = 0, playSound: Bool = true) {
        rivalTask?.cancel()
        rivalIndex = min(max(0, rivalIdx), RivalProfile.ladder.count - 1)
        let stack = rival.startingChips
        playerChips = stack
        rivalChips = stack
        handNumber = 0
        outcome = .ongoing
        playerIsButton = true
        dealNextHand(playSound: playSound)
    }

    func nextRival() {
        let next = rivalIndex + 1
        if next < RivalProfile.ladder.count {
            startMatch(rivalIdx: next, playSound: true)
        } else {
            startMatch(rivalIdx: 0, playSound: true)
        }
    }

    func rematchSameRival() {
        startMatch(rivalIdx: rivalIndex, playSound: true)
    }

    func dealNextHand(playSound: Bool = true) {
        guard outcome == .ongoing else {
            if outcome == .rivalBusted {
                nextRival()
            } else if outcome == .champion {
                startMatch(rivalIdx: 0, playSound: playSound)
            } else {
                rematchSameRival()
            }
            return
        }
        rivalTask?.cancel()

        if handNumber > 0 {
            playerIsButton.toggle()
        }
        handNumber += 1

        deck = PlayingCard.fullDeck()
        community = []
        playerHand = [drawCard(), drawCard()]
        rivalHand = [drawCard(), drawCard()]
        rivalCardsRevealed = false
        rivalHandLabel = nil
        winningCardIDs = []
        rivalActionBubble = nil
        resultDelta = nil
        pot = 0
        playerBet = 0
        rivalBet = 0
        street = .preflop
        handEnded = false
        actionsThisStreet = 0
        raisesThisStreet = 0

        if playerIsButton {
            postBlind(isPlayer: true, amount: smallBlind)
            postBlind(isPlayer: false, amount: bigBlind)
            statusText = "Your turn · Call $\(min(playerToCall, playerChips)) or raise"
            turn = .player
        } else {
            postBlind(isPlayer: false, amount: smallBlind)
            postBlind(isPlayer: true, amount: bigBlind)
            statusText = "\(rival.name) to act…"
            turn = .rival
        }

        if playSound {
            SoundEngine.shared.playCardDeal(count: 4)
        }

        if (playerChips == 0 || rivalChips == 0) && playerBet == rivalBet {
            runOutBoardToShowdown()
            return
        }

        if turn == .rival {
            scheduleRivalMove()
        }
    }

    private func drawCard() -> PlayingCard {
        if deck.isEmpty { deck = PlayingCard.fullDeck() }
        return deck.removeLast()
    }

    private func postBlind(isPlayer: Bool, amount: Int) {
        if isPlayer {
            let posted = min(playerChips, amount)
            playerChips -= posted
            playerBet += posted
            pot += posted
        } else {
            let posted = min(rivalChips, amount)
            rivalChips -= posted
            rivalBet += posted
            pot += posted
        }
    }

    // MARK: - Player Actions

    func playerFold() {
        guard turn == .player, !handEnded else { return }
        let lost = playerBet
        SoundEngine.shared.playBust()
        resultDelta = lost > 0 ? "-$\(lost)" : nil
        resultDeltaPositive = false
        finishHand(winnerIsPlayer: false, reason: "You folded · \(rival.name) takes $\(pot)")
    }

    func playerCheckOrCall() {
        guard turn == .player, !handEnded else { return }
        let toCall = playerToCall
        if toCall == 0 {
            SoundEngine.shared.playCardHold(held: false)
        } else {
            let paid = min(playerChips, toCall)
            playerChips -= paid
            playerBet += paid
            pot += paid
            SoundEngine.shared.playChipTick(step: 3)
        }
        actionsThisStreet += 1
        afterAction(actorIsPlayer: true)
    }

    func playerRaise() {
        guard canPlayerRaise else { return }
        let targetTotal = playerRaiseToTotal
        let putIn = min(playerChips, targetTotal - playerBet)
        guard putIn > playerToCall else {
            playerCheckOrCall()
            return
        }
        playerChips -= putIn
        playerBet += putIn
        pot += putIn
        raisesThisStreet += 1
        SoundEngine.shared.playMultPop(step: 2)
        actionsThisStreet = 1
        afterAction(actorIsPlayer: true)
    }

    func playerAllIn() {
        guard canPlayerAllIn else { return }
        let putIn = playerChips
        playerChips = 0
        playerBet += putIn
        pot += putIn
        raisesThisStreet += 1
        SoundEngine.shared.playMultPop(step: 5)
        shakeTrigger += 0.8
        actionsThisStreet = 1
        afterAction(actorIsPlayer: true)
    }

    // MARK: - Street Flow

    private func afterAction(actorIsPlayer: Bool) {
        let betsEven = (playerBet == rivalBet)
        let someoneAllIn = (playerChips == 0 || rivalChips == 0)

        // Short-stack all-in call: refund uncalled excess so table chips stay conserved
        if someoneAllIn && !betsEven {
            if actorIsPlayer && playerChips == 0 && playerBet < rivalBet {
                let refund = rivalBet - playerBet
                rivalBet -= refund
                rivalChips += refund
                pot -= refund
                turn = .none
                runOutBoardToShowdown()
                return
            }
            if !actorIsPlayer && rivalChips == 0 && rivalBet < playerBet {
                let refund = playerBet - rivalBet
                playerBet -= refund
                playerChips += refund
                pot -= refund
                turn = .none
                runOutBoardToShowdown()
                return
            }
        }

        if betsEven && someoneAllIn {
            turn = .none
            runOutBoardToShowdown()
            return
        }

        if betsEven && actionsThisStreet >= 2 {
            advanceStreet()
            return
        }

        if actorIsPlayer {
            turn = .rival
            statusText = "\(rival.name) thinking…"
            scheduleRivalMove()
        } else {
            turn = .player
            if playerToCall > 0 {
                statusText = "\(rival.name) bet $\(playerToCall) to call"
            } else {
                statusText = "Your turn · Check or Raise"
            }
        }
    }

    private func advanceStreet() {
        playerBet = 0
        rivalBet = 0
        actionsThisStreet = 0
        raisesThisStreet = 0
        rivalActionBubble = nil

        switch street {
        case .preflop:
            street = .flop
            community.append(contentsOf: [drawCard(), drawCard(), drawCard()])
            SoundEngine.shared.playCardDeal(count: 3)
        case .flop:
            street = .turn
            community.append(drawCard())
            SoundEngine.shared.playCardDeal(count: 1)
        case .turn:
            street = .river
            community.append(drawCard())
            SoundEngine.shared.playCardDeal(count: 1)
        case .river:
            resolveShowdown()
            return
        case .showdown:
            return
        }

        if playerIsButton {
            turn = .rival
            statusText = "\(rival.name) to act…"
            scheduleRivalMove()
        } else {
            turn = .player
            statusText = "Your turn · Check or Raise"
        }
    }

    private func runOutBoardToShowdown() {
        rivalCardsRevealed = true
        statusText = "ALL-IN SHOWDOWN!"
        rivalTask?.cancel()
        rivalTask = Task { @MainActor in
            while self.community.count < 5 {
                try? await Task.sleep(nanoseconds: 520_000_000)
                guard !Task.isCancelled else { return }
                if self.community.isEmpty {
                    self.street = .flop
                    self.community.append(contentsOf: [self.drawCard(), self.drawCard(), self.drawCard()])
                    SoundEngine.shared.playCardDeal(count: 3)
                } else if self.community.count == 3 {
                    self.street = .turn
                    self.community.append(self.drawCard())
                    SoundEngine.shared.playCardDeal(count: 1)
                } else {
                    self.street = .river
                    self.community.append(self.drawCard())
                    SoundEngine.shared.playCardDeal(count: 1)
                }
            }
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled else { return }
            self.resolveShowdown()
        }
    }

    private func resolveShowdown() {
        street = .showdown
        rivalCardsRevealed = true
        turn = .none

        let pScore = Self.evaluateBest(hole: playerHand, board: community)
        let rScore = Self.evaluateBest(hole: rivalHand, board: community)
        rivalHandLabel = rScore.shortLabel

        if pScore > rScore {
            winningCardIDs = pScore.cardsUsed
            resultDelta = "+$\(pot)"
            resultDeltaPositive = true
            finishHand(winnerIsPlayer: true, reason: "You win $\(pot)! \(pScore.shortLabel) beats \(rScore.shortLabel)")
        } else if rScore > pScore {
            winningCardIDs = rScore.cardsUsed
            resultDelta = "-$\(pot)"
            resultDeltaPositive = false
            finishHand(winnerIsPlayer: false, reason: "\(rival.name) wins! \(rScore.shortLabel) beats \(pScore.shortLabel)")
        } else {
            let half = pot / 2
            playerChips += half
            rivalChips += (pot - half)
            winningCardIDs = pScore.cardsUsed.union(rScore.cardsUsed)
            resultDelta = "SPLIT"
            resultDeltaPositive = true
            handEnded = true
            statusText = "Split pot! Both \(pScore.shortLabel)"
            SoundEngine.shared.playChipTick(step: 5)
            checkMatchEnd()
        }
    }

    private func finishHand(winnerIsPlayer: Bool, reason: String) {
        handEnded = true
        turn = .none
        statusText = reason

        if winnerIsPlayer {
            if resultDelta == nil {
                resultDelta = "+$\(pot)"
                resultDeltaPositive = true
            }
            playerChips += pot
            // Tougher real stakes: winning a pot feeds 1/3 into your Casino Wallet
            let bankGain = max(15, pot / 3)
            casinoStore?.awardWin(bankGain, netLabel: "+$\(bankGain) Bank")
            SoundEngine.shared.playCashOut()
        } else {
            rivalChips += pot
            // Losing a Hold'em pot hurts your Casino Wallet too!
            let penalty = min(playerBet, 60)
            if penalty > 0, let store = casinoStore {
                let actual = min(store.bankroll, penalty)
                store.bankroll -= actual
                store.registerLoss(amount: actual)
            } else {
                casinoStore?.registerLoss(amount: 0)
            }
            shakeTrigger += 1.4
            SoundEngine.shared.playBust()
        }
        checkMatchEnd()
    }

    private func checkMatchEnd() {
        if rivalChips <= 0 {
            knockouts += 1
            PokerStats.recordKnockout(rivalIndex: rivalIndex)
            let koBonus = [250, 400, 600, 1000][min(rivalIndex, 3)]
            casinoStore?.awardWin(koBonus, netLabel: "KO +$\(koBonus)!")
            if rivalIndex + 1 >= RivalProfile.ladder.count {
                outcome = .champion
                statusText = "CHAMPION! +$\(koBonus) bonus!"
            } else {
                outcome = .rivalBusted
                let nextName = RivalProfile.ladder[rivalIndex + 1].name
                statusText = "\(rival.name) busted (+$\(koBonus))! Next: \(nextName)"
            }
            SoundEngine.shared.playStageClear()
        } else if playerChips <= 0 {
            outcome = .playerBusted
            statusText = "You went broke to \(rival.name)!"
            SoundEngine.shared.playBust()
        }
    }

    // MARK: - Competitive Draw-Aware Rival AI

    private func scheduleRivalMove() {
        rivalTask?.cancel()
        rivalTask = Task { @MainActor in
            let delay = UInt64(Double.random(in: 0.44...0.78) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, self.turn == .rival, !self.handEnded else { return }
            self.executeRivalDecision()
        }
    }

    private func executeRivalDecision() {
        let toCall = rivalToCall
        let strength = evaluateRivalStrength() // 0.0 ... 1.0 (draw-aware!)
        let hasDraw = rivalHasStrongDraw()
        let roll = Double.random(in: 0...1)
        let agg = rival.aggression
        let bluff = rival.bluffRate
        let disc = rival.discipline

        // Facing a bet or raise
        if toCall > 0 {
            let potOdds = Double(toCall) / Double(max(1, pot + toCall))
            let pressure = Double(toCall) / Double(max(1, rivalChips + rivalBet))
            let isFacingBigJam = pressure >= 0.45

            // All-in call decision
            if rivalChips <= toCall {
                let threshold = 0.56 + (disc - 0.6) * 0.14
                if strength >= threshold || (hasDraw && street != .river && potOdds <= 0.34) {
                    rivalCall(toCall)
                } else {
                    rivalFold()
                }
                return
            }

            // Very strong hand: 3-bet / raise aggressively or sneaky trap (especially Rook!)
            if strength >= 0.80 {
                if raisesThisStreet < 2 && roll < agg * 0.78 {
                    rivalRaise(multiplier: strength >= 0.90 ? 1.05 : 0.82)
                } else {
                    rivalCall(toCall)
                }
                return
            }

            // Good made hand (strong top pair / overpair / two pair)
            if strength >= 0.62 {
                if raisesThisStreet < 2 && !isFacingBigJam && roll < agg * 0.44 {
                    rivalRaise(multiplier: 0.72)
                } else {
                    rivalCall(toCall)
                }
                return
            }

            // Solid draw on Flop/Turn — call odds or semi-bluff raise!
            if hasDraw && street != .river {
                if potOdds <= 0.36 || roll < bluff * 0.7 {
                    if raisesThisStreet == 0 && roll < bluff * 0.45 {
                        rivalRaise(multiplier: 0.75)
                    } else {
                        rivalCall(toCall)
                    }
                    return
                }
            }

            // Marginal hand: tightly respects pot odds & discipline so rival doesn't donate chips!
            let callFloor = max(0.38, potOdds + 0.16 * disc)
            if strength >= callFloor && (!isFacingBigJam || strength >= 0.56) {
                rivalCall(toCall)
            } else if !isFacingBigJam && raisesThisStreet == 0 && roll < bluff * 0.35 && strength >= 0.30 {
                // Occasional sharp float / bluff-raise
                rivalRaise(multiplier: 0.80)
            } else {
                rivalFold()
            }
            return
        }

        // First to act / checked to
        if strength >= 0.78 {
            // Mix slow-play trap (Rook loves traps) vs strong value bet
            let trapChance = max(0.08, 0.30 - (agg - 0.55) * 0.45)
            if roll < trapChance {
                rivalCheck()
            } else {
                rivalRaise(multiplier: strength >= 0.88 ? 0.95 : 0.72)
            }
        } else if strength >= 0.55 && roll < agg * 0.78 {
            rivalRaise(multiplier: 0.65)
        } else if (hasDraw && street != .river && roll < agg * 0.52) {
            // Aggressive semi-bluff!
            rivalRaise(multiplier: 0.68)
        } else if roll < bluff * 0.72 && rivalChips >= bigBlind * 2 {
            // Classic heads-up continuation / steal bluff
            rivalRaise(multiplier: 0.62)
        } else {
            rivalCheck()
        }
    }

    private func rivalCheck() {
        SoundEngine.shared.playCardHold(held: false)
        rivalActionBubble = "CHECK"
        actionsThisStreet += 1
        afterAction(actorIsPlayer: false)
    }

    private func rivalFold() {
        SoundEngine.shared.playCashOut()
        rivalActionBubble = "FOLD"
        finishHand(winnerIsPlayer: true, reason: "\(rival.name) folded! +$\(pot)")
    }

    private func rivalCall(_ toCall: Int) {
        let paid = min(rivalChips, toCall)
        rivalChips -= paid
        rivalBet += paid
        pot += paid
        SoundEngine.shared.playChipTick(step: 2)
        rivalActionBubble = rivalChips == 0 ? "ALL-IN" : "CALL $\(paid)"
        actionsThisStreet += 1
        afterAction(actorIsPlayer: false)
    }

    private func rivalRaise(multiplier: Double) {
        let basePot = max(bigBlind * 2, pot + rivalToCall)
        let rawStep = Int((Double(basePot) * multiplier).rounded())
        let step = max(bigBlind, ((rawStep + 5) / 10) * 10)
        let targetTotal = min(rivalBet + rivalChips, playerBet + step)
        let putIn = targetTotal - rivalBet
        guard putIn > rivalToCall else {
            rivalCall(rivalToCall)
            return
        }
        rivalChips -= putIn
        rivalBet += putIn
        pot += putIn
        raisesThisStreet += 1
        SoundEngine.shared.playMultPop(step: 1)
        rivalActionBubble = rivalChips == 0 ? "ALL-IN!" : "RAISE $\(rivalBet)"
        actionsThisStreet = 1
        afterAction(actorIsPlayer: false)
    }

    private func evaluateRivalStrength() -> Double {
        guard rivalHand.count == 2 else { return 0.2 }

        if community.isEmpty {
            let r1 = rivalHand[0].rank
            let r2 = rivalHand[1].rank
            let high = Double(max(r1, r2))
            let low = Double(min(r1, r2))
            let suited = rivalHand[0].suit == rivalHand[1].suit
            let gap = abs(r1 - r2)

            if r1 == r2 {
                // Pocket pairs: 22 (~0.62) up to AA (~0.98)
                return min(0.99, 0.58 + high * 0.029)
            }
            // High cards / broadways / suited connectors
            var s = (high * 1.15 + low * 0.65) / 29.0
            if suited { s += 0.11 }
            if gap == 1 { s += 0.07 } else if gap == 2 { s += 0.03 }
            if high == 14 && low >= 10 { s += 0.14 }
            return min(0.92, s)
        }

        let best = Self.evaluateBest(hole: rivalHand, board: community)
        let boardMax = community.map(\.rank).max() ?? 10
        let holeMax = rivalHand.map(\.rank).max() ?? 10
        let holePair = rivalHand[0].rank == rivalHand[1].rank

        switch best.category {
        case 0:
            // Unpaired air — value overcards slightly
            var s = 0.18 + Double(best.kickers.first ?? 2) * 0.011
            if holeMax > boardMax { s += 0.08 }
            return min(0.42, s)
        case 1:
            let pairRank = best.kickers.first ?? 2
            let kicker = best.kickers.dropFirst().first ?? 2
            // Distinguish overpair / top pair / middle pair / board pair!
            if holePair && pairRank > boardMax {
                return min(0.84, 0.72 + Double(pairRank) * 0.008) // Overpair!
            } else if pairRank == boardMax && (rivalHand[0].rank == pairRank || rivalHand[1].rank == pairRank) {
                return min(0.76, 0.60 + Double(kicker) * 0.010) // Top pair!
            } else if rivalHand[0].rank == pairRank || rivalHand[1].rank == pairRank {
                return min(0.58, 0.44 + Double(pairRank) * 0.008) // Middle/bottom pair
            } else {
                return 0.30 + Double(holeMax) * 0.010 // Just playing the board pair
            }
        case 2:
            return 0.80
        case 3:
            return 0.87
        case 4:
            return 0.91
        case 5:
            return 0.94
        case 6:
            return 0.97
        default:
            return 0.99
        }
    }

    private func rivalHasStrongDraw() -> Bool {
        let all = rivalHand + community
        guard all.count >= 5 && all.count <= 6 else { return false }
        // 4 to a flush
        var suitCounts: [CardSuit: Int] = [:]
        for c in all { suitCounts[c.suit, default: 0] += 1 }
        if suitCounts.values.contains(where: { $0 == 4 }) { return true }

        // Open-ended straight draw (4 consecutive unique ranks)
        let ranks = Array(Set(all.map(\.rank))).sorted()
        var run = 1
        for i in 1..<ranks.count {
            if ranks[i] == ranks[i - 1] + 1 {
                run += 1
                if run >= 4 { return true }
            } else {
                run = 1
            }
        }
        return false
    }

    // MARK: - Exact Best-5-of-N Hold'em Evaluator

    static func evaluateBest(hole: [PlayingCard], board: [PlayingCard]) -> HandScore {
        let all = hole + board
        if all.count < 5 {
            if hole.count == 2 && hole[0].rank == hole[1].rank {
                return HandScore(category: 1, kickers: [hole[0].rank], cardsUsed: Set(hole.map(\.id)))
            }
            let sorted = hole.sorted(by: { $0.rank > $1.rank })
            return HandScore(category: 0, kickers: sorted.map(\.rank), cardsUsed: Set(sorted.prefix(1).map(\.id)))
        }

        var best: HandScore? = nil
        let n = all.count
        for i in 0..<(n - 4) {
            for j in (i + 1)..<(n - 3) {
                for k in (j + 1)..<(n - 2) {
                    for l in (k + 1)..<(n - 1) {
                        for m in (l + 1)..<n {
                            let score = evaluateFive([all[i], all[j], all[k], all[l], all[m]])
                            if best == nil || score > best! {
                                best = score
                            }
                        }
                    }
                }
            }
        }
        return best!
    }

    private static func evaluateFive(_ cards: [PlayingCard]) -> HandScore {
        let sortedRanks = cards.map(\.rank).sorted(by: >)
        let ids = Set(cards.map(\.id))
        let isFlush = Set(cards.map(\.suit)).count == 1

        let uniqueAsc = Array(Set(sortedRanks)).sorted()
        let isWheel = (uniqueAsc == [2, 3, 4, 5, 14])
        let isNormalStraight = (uniqueAsc.count == 5 && uniqueAsc.last! - uniqueAsc.first! == 4)
        let isStraight = isNormalStraight || isWheel
        let straightHigh = isWheel ? 5 : (uniqueAsc.last ?? 0)

        var freq: [Int: Int] = [:]
        for r in sortedRanks { freq[r, default: 0] += 1 }
        let groups = freq.sorted {
            if $0.value != $1.value { return $0.value > $1.value }
            return $0.key > $1.key
        }

        if isFlush && isStraight {
            return HandScore(category: straightHigh == 14 ? 9 : 8, kickers: [straightHigh], cardsUsed: ids)
        }
        if groups[0].value == 4 {
            return HandScore(category: 7, kickers: [groups[0].key, groups[1].key], cardsUsed: ids)
        }
        if groups[0].value == 3 && groups[1].value == 2 {
            return HandScore(category: 6, kickers: [groups[0].key, groups[1].key], cardsUsed: ids)
        }
        if isFlush {
            return HandScore(category: 5, kickers: sortedRanks, cardsUsed: ids)
        }
        if isStraight {
            return HandScore(category: 4, kickers: [straightHigh], cardsUsed: ids)
        }
        if groups[0].value == 3 {
            return HandScore(category: 3, kickers: [groups[0].key] + groups.dropFirst().map(\.key), cardsUsed: ids)
        }
        if groups[0].value == 2 && groups[1].value == 2 {
            let hp = max(groups[0].key, groups[1].key)
            let lp = min(groups[0].key, groups[1].key)
            return HandScore(category: 2, kickers: [hp, lp, groups[2].key], cardsUsed: ids)
        }
        if groups[0].value == 2 {
            return HandScore(category: 1, kickers: [groups[0].key] + groups.dropFirst().map(\.key), cardsUsed: ids)
        }
        return HandScore(category: 0, kickers: sortedRanks, cardsUsed: ids)
    }
}
