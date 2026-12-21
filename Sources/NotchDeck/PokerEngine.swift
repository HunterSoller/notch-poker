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

/// Comparable 5-card Texas Hold'em hand rank with full kicker tie-breaking.
struct HandScore: Comparable, Equatable {
    let category: Int // 0=High Card ... 9=Royal Flush
    let kickers: [Int]
    let cardsUsed: Set<UUID>

    var label: String {
        switch category {
        case 0: return "High Card"
        case 1: return "Pair"
        case 2: return "Two Pair"
        case 3: return "Three of a Kind"
        case 4: return "Straight"
        case 5: return "Flush"
        case 6: return "Full House"
        case 7: return "Four of a Kind"
        case 8: return "Straight Flush"
        case 9: return "Royal Flush"
        default: return "High Card"
        }
    }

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
        case 0: return Color.white.opacity(0.45)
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
}

enum TurnOwner: Equatable {
    case player
    case bot
    case none
}

enum MatchOutcome: Equatable {
    case ongoing
    case playerWonMatch
    case botWonMatch
}

/// Snappy 1v1 Heads-Up Texas Hold'em Poker Engine.
@MainActor
final class HoldemEngine: ObservableObject {
    // Stacks & blinds
    let startingStack = 500
    let smallBlind = 10
    let bigBlind = 20

    @Published var playerChips: Int = 500
    @Published var botChips: Int = 500
    @Published var pot: Int = 0
    @Published var playerBet: Int = 0
    @Published var botBet: Int = 0
    @Published var playerIsButton: Bool = true

    // Cards
    @Published var playerHand: [PlayingCard] = []
    @Published var botHand: [PlayingCard] = []
    @Published var community: [PlayingCard] = []

    // Round state
    @Published var street: Street = .preflop
    @Published var turn: TurnOwner = .none
    @Published var botCardsRevealed: Bool = false
    @Published var winningCardIDs: Set<UUID> = []
    @Published var statusText: String = ""
    @Published var botActionBubble: String? = nil
    @Published var playerActionBubble: String? = nil
    @Published var handEnded: Bool = false
    @Published var outcome: MatchOutcome = .ongoing
    @Published var matchesWon: Int = PokerStats.matchesWon
    @Published var shakeTrigger: CGFloat = 0

    // Internal betting state
    private var deck: [PlayingCard] = []
    private var actionsThisStreet: Int = 0
    private var botTask: Task<Void, Never>?

    init() {
        startNewMatch(playSound: false)
    }

    var currentStreetHighBet: Int { max(playerBet, botBet) }
    var playerToCall: Int { max(0, botBet - playerBet) }
    var botToCall: Int { max(0, playerBet - botBet) }

    var playerRaiseAmount: Int {
        // Clean, snappy default raise increment based on street
        let base = (street == .preflop || street == .flop) ? 40 : 60
        let maxTotal = playerBet + playerChips
        let minTotal = botBet + min(bigBlind, max(0, maxTotal - botBet))
        return max(0, min(maxTotal, max(minTotal, botBet + base)) - playerBet)
    }

    var canPlayerRaise: Bool {
        guard turn == .player, !handEnded, outcome == .ongoing else { return false }
        return playerChips > playerToCall && botChips > 0
    }

    var playerBestHand: HandScore? {
        guard playerHand.count == 2 else { return nil }
        return Self.evaluateBest(hole: playerHand, board: community)
    }

    var botBestHand: HandScore? {
        guard botHand.count == 2 else { return nil }
        return Self.evaluateBest(hole: botHand, board: community)
    }

    // MARK: - Match & Hand Lifecycle

    func startNewMatch(playSound: Bool = true) {
        botTask?.cancel()
        playerChips = startingStack
        botChips = startingStack
        outcome = .ongoing
        playerIsButton = true
        dealNextHand(playSound: playSound)
    }

    func dealNextHand(playSound: Bool = true) {
        guard outcome == .ongoing else {
            startNewMatch(playSound: playSound)
            return
        }
        botTask?.cancel()

        // Alternate dealer button each hand
        if pot > 0 || !playerHand.isEmpty {
            playerIsButton.toggle()
        }

        deck = PlayingCard.fullDeck()
        community = []
        playerHand = [drawCard(), drawCard()]
        botHand = [drawCard(), drawCard()]
        botCardsRevealed = false
        winningCardIDs = []
        botActionBubble = nil
        playerActionBubble = nil
        pot = 0
        playerBet = 0
        botBet = 0
        street = .preflop
        handEnded = false
        actionsThisStreet = 0

        // Heads-up rule: Button posts Small Blind and acts FIRST preflop
        if playerIsButton {
            postBlind(isPlayer: true, amount: smallBlind)
            postBlind(isPlayer: false, amount: bigBlind)
            statusText = "Your turn"
            turn = .player
        } else {
            postBlind(isPlayer: false, amount: smallBlind)
            postBlind(isPlayer: true, amount: bigBlind)
            statusText = "Bot thinking…"
            turn = .bot
        }

        if playSound {
            SoundEngine.shared.playCardDeal(count: 4)
        }

        // If either player is already all-in from blinds, auto-run board
        if playerChips == 0 || botChips == 0 {
            if playerBet == botBet {
                runOutBoardToShowdown()
                return
            }
        }

        if turn == .bot {
            scheduleBotMove()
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
            let posted = min(botChips, amount)
            botChips -= posted
            botBet += posted
            pot += posted
        }
    }

    // MARK: - Player Actions

    func playerFold() {
        guard turn == .player, !handEnded else { return }
        SoundEngine.shared.playBust()
        playerActionBubble = "FOLD"
        finishHand(winner: .bot, reason: "You folded")
    }

    func playerCheckOrCall() {
        guard turn == .player, !handEnded else { return }
        let toCall = playerToCall
        if toCall == 0 {
            SoundEngine.shared.playCardHold(held: false)
            playerActionBubble = "CHECK"
        } else {
            let paid = min(playerChips, toCall)
            playerChips -= paid
            playerBet += paid
            pot += paid
            SoundEngine.shared.playChipTick(step: 3)
            playerActionBubble = playerChips == 0 ? "ALL-IN" : "CALL $\(paid)"
        }
        actionsThisStreet += 1
        afterAction(actorIsPlayer: true)
    }

    func playerRaise() {
        guard canPlayerRaise else { return }
        let putIn = playerRaiseAmount
        let actual = min(playerChips, putIn)
        guard actual > playerToCall else {
            playerCheckOrCall()
            return
        }
        playerChips -= actual
        playerBet += actual
        pot += actual
        SoundEngine.shared.playMultPop(step: 2)
        playerActionBubble = playerChips == 0 ? "ALL-IN!" : "RAISE $\(playerBet)"
        actionsThisStreet = 1 // Opponent must respond!
        afterAction(actorIsPlayer: true)
    }

    // MARK: - Street Progression

    private func afterAction(actorIsPlayer: Bool) {
        let betsEven = (playerBet == botBet)
        let someoneAllIn = (playerChips == 0 || botChips == 0)

        // Short-stack all-in call: if the acting player went all-in for LESS than the opponent's bet,
        // refund the uncalled excess so total chips remain conserved, then run out to showdown.
        if someoneAllIn && !betsEven {
            if actorIsPlayer && playerChips == 0 && playerBet < botBet {
                let refund = botBet - playerBet
                botBet -= refund
                botChips += refund
                pot -= refund
                turn = .none
                runOutBoardToShowdown()
                return
            }
            if !actorIsPlayer && botChips == 0 && botBet < playerBet {
                let refund = playerBet - botBet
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

        // Pass turn to opponent
        if actorIsPlayer {
            turn = .bot
            statusText = "Bot thinking…"
            scheduleBotMove()
        } else {
            turn = .player
            statusText = playerToCall > 0 ? "Call $\(min(playerToCall, playerChips))?" : "Your turn"
        }
    }

    private func advanceStreet() {
        playerBet = 0
        botBet = 0
        actionsThisStreet = 0
        playerActionBubble = nil
        botActionBubble = nil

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

        // Postflop heads-up rule: Big Blind (non-button) acts FIRST
        if playerIsButton {
            turn = .bot
            statusText = "Bot thinking…"
            scheduleBotMove()
        } else {
            turn = .player
            statusText = "Your turn"
        }
    }

    private func runOutBoardToShowdown() {
        botCardsRevealed = true
        statusText = "All-in!"
        botTask?.cancel()
        botTask = Task { @MainActor in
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
        botCardsRevealed = true
        turn = .none

        let pScore = Self.evaluateBest(hole: playerHand, board: community)
        let bScore = Self.evaluateBest(hole: botHand, board: community)

        if pScore > bScore {
            winningCardIDs = pScore.cardsUsed
            finishHand(winner: .player, reason: "You win! \(pScore.shortLabel)")
        } else if bScore > pScore {
            winningCardIDs = bScore.cardsUsed
            finishHand(winner: .bot, reason: "Bot wins · \(bScore.shortLabel)")
        } else {
            // Split pot evenly
            let half = pot / 2
            playerChips += half
            botChips += (pot - half)
            winningCardIDs = pScore.cardsUsed.union(bScore.cardsUsed)
            handEnded = true
            statusText = "Split pot! \(pScore.shortLabel)"
            SoundEngine.shared.playChipTick(step: 5)
            checkMatchEnd()
        }
    }

    private enum Winner { case player, bot }

    private func finishHand(winner: Winner, reason: String) {
        handEnded = true
        turn = .none
        statusText = reason

        if winner == .player {
            playerChips += pot
            PokerStats.recordHandWin()
            SoundEngine.shared.playCashOut()
        } else {
            botChips += pot
            shakeTrigger += 1.2
            SoundEngine.shared.playBust()
        }
        checkMatchEnd()
    }

    private func checkMatchEnd() {
        if botChips <= 0 {
            outcome = .playerWonMatch
            matchesWon += 1
            PokerStats.recordMatchWin()
            statusText = "You busted the Bot!"
            SoundEngine.shared.playStageClear()
        } else if playerChips <= 0 {
            outcome = .botWonMatch
            statusText = "Bot took your stack"
        }
    }

    // MARK: - Playful, Smart Bot AI

    private func scheduleBotMove() {
        botTask?.cancel()
        botTask = Task { @MainActor in
            let delay = UInt64(Double.random(in: 0.42...0.72) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, self.turn == .bot, !self.handEnded else { return }
            self.executeBotDecision()
        }
    }

    private func executeBotDecision() {
        let toCall = botToCall
        let strength = botHandStrength() // 0.0 ... 1.0
        let bluffRoll = Double.random(in: 0...1)

        // Decision when facing a bet
        if toCall > 0 {
            let potOdds = Double(toCall) / Double(max(1, pot + toCall))
            if botChips <= toCall {
                // Calling all-in
                if strength >= 0.42 || bluffRoll < 0.14 {
                    botCall(toCall)
                } else {
                    botFold()
                }
                return
            }

            if strength > 0.72 {
                if bluffRoll < 0.58 {
                    botRaise()
                } else {
                    botCall(toCall)
                }
            } else if strength >= potOdds + 0.10 || bluffRoll < 0.22 {
                botCall(toCall)
            } else {
                botFold()
            }
            return
        }

        // Decision when checked to / first to act
        if strength > 0.68 && bluffRoll < 0.68 {
            botRaise()
        } else if strength > 0.45 && bluffRoll < 0.30 {
            botRaise()
        } else if bluffRoll < 0.16 && botChips >= bigBlind * 2 {
            botRaise() // cheeky bluff!
        } else {
            SoundEngine.shared.playCardHold(held: false)
            botActionBubble = "CHECK"
            actionsThisStreet += 1
            afterAction(actorIsPlayer: false)
        }
    }

    private func botFold() {
        SoundEngine.shared.playCashOut()
        botActionBubble = "FOLD"
        finishHand(winner: .player, reason: "Bot folded!")
    }

    private func botCall(_ toCall: Int) {
        let paid = min(botChips, toCall)
        botChips -= paid
        botBet += paid
        pot += paid
        SoundEngine.shared.playChipTick(step: 2)
        botActionBubble = botChips == 0 ? "ALL-IN" : "CALL $\(paid)"
        actionsThisStreet += 1
        afterAction(actorIsPlayer: false)
    }

    private func botRaise() {
        let step = (street == .preflop || street == .flop) ? 40 : 60
        let targetTotal = min(botBet + botChips, max(playerBet + bigBlind, playerBet + step))
        let putIn = targetTotal - botBet
        guard putIn > botToCall else {
            botCall(botToCall)
            return
        }
        botChips -= putIn
        botBet += putIn
        pot += putIn
        SoundEngine.shared.playMultPop(step: 1)
        botActionBubble = botChips == 0 ? "ALL-IN!" : "RAISE $\(botBet)"
        actionsThisStreet = 1
        afterAction(actorIsPlayer: false)
    }

    private func botHandStrength() -> Double {
        if community.isEmpty {
            // Preflop 2-card heuristic
            guard botHand.count == 2 else { return 0.3 }
            let r1 = botHand[0].rank
            let r2 = botHand[1].rank
            let high = Double(max(r1, r2))
            let low = Double(min(r1, r2))
            let suited = botHand[0].suit == botHand[1].suit
            let paired = r1 == r2
            if paired { return min(1.0, 0.56 + high * 0.032) }
            var s = (high + low * 0.6) / 24.0
            if suited { s += 0.10 }
            if abs(r1 - r2) <= 2 { s += 0.06 }
            return min(0.95, s)
        } else {
            let best = Self.evaluateBest(hole: botHand, board: community)
            let base: Double
            switch best.category {
            case 0: base = 0.24 + Double(best.kickers.first ?? 2) * 0.014
            case 1: base = 0.50 + Double(best.kickers.first ?? 2) * 0.016
            case 2: base = 0.72
            case 3: base = 0.82
            case 4: base = 0.88
            case 5: base = 0.91
            case 6: base = 0.95
            default: base = 0.99
            }
            return min(1.0, base)
        }
    }

    // MARK: - Exact Best-5-of-N Hold'em Evaluator

    static func evaluateBest(hole: [PlayingCard], board: [PlayingCard]) -> HandScore {
        let all = hole + board
        if all.count < 5 {
            // Preflop convenience label (Pair or High Card)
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
                            let five = [all[i], all[j], all[k], all[l], all[m]]
                            let score = evaluateFive(five)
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
        // Sort by frequency desc, then rank desc
        let groups = freq.sorted {
            if $0.value != $1.value { return $0.value > $1.value }
            return $0.key > $1.key
        }

        if isFlush && isStraight {
            if straightHigh == 14 {
                return HandScore(category: 9, kickers: [14], cardsUsed: ids)
            }
            return HandScore(category: 8, kickers: [straightHigh], cardsUsed: ids)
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
            let kickers = [groups[0].key] + groups.dropFirst().map(\.key)
            return HandScore(category: 3, kickers: kickers, cardsUsed: ids)
        }
        if groups[0].value == 2 && groups[1].value == 2 {
            let highPair = max(groups[0].key, groups[1].key)
            let lowPair = min(groups[0].key, groups[1].key)
            return HandScore(category: 2, kickers: [highPair, lowPair, groups[2].key], cardsUsed: ids)
        }
        if groups[0].value == 2 {
            let kickers = [groups[0].key] + groups.dropFirst().map(\.key)
            return HandScore(category: 1, kickers: kickers, cardsUsed: ids)
        }
        return HandScore(category: 0, kickers: sortedRanks, cardsUsed: ids)
    }
}
