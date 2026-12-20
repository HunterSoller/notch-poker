import SwiftUI

enum CardSuit: String, CaseIterable {
    case spades = "♠"
    case hearts = "♥"
    case diamonds = "♦"
    case clubs = "♣"

    var isRed: Bool {
        self == .hearts || self == .diamonds
    }

    var color: Color {
        isRed ? Theme.suitRed : Theme.suitInk
    }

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
    var isHeld: Bool = false
    var isBouncing: Bool = false
    var restingTilt: Double = 0

    var rankLabel: String {
        switch rank {
        case 11: return "J"
        case 12: return "Q"
        case 13: return "K"
        case 14: return "A"
        default: return "\(rank)"
        }
    }

    var chipValue: Int {
        switch rank {
        case 14: return 11
        case 11, 12, 13: return 10
        default: return rank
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

enum PokerHandRank: String, Equatable {
    case highCard = "HIGH"
    case pair = "PAIR"
    case twoPair = "2 PAIR"
    case trips = "TRIPS"
    case straight = "STRAIGHT"
    case flush = "FLUSH"
    case fullHouse = "FULL HSE"
    case quads = "QUADS"
    case straightFlush = "ST FLUSH"
    case royalFlush = "ROYAL!"

    var baseChips: Int {
        switch self {
        case .highCard: return 8
        case .pair: return 16
        case .twoPair: return 28
        case .trips: return 40
        case .straight: return 54
        case .flush: return 60
        case .fullHouse: return 74
        case .quads: return 105
        case .straightFlush: return 130
        case .royalFlush: return 180
        }
    }

    var baseMult: Int {
        switch self {
        case .highCard: return 1
        case .pair: return 2
        case .twoPair: return 3
        case .trips: return 4
        case .straight: return 5
        case .flush: return 5
        case .fullHouse: return 6
        case .quads: return 8
        case .straightFlush: return 10
        case .royalFlush: return 14
        }
    }

    var badgeColor: Color {
        switch self {
        case .highCard: return Color.white.opacity(0.45)
        case .pair, .twoPair: return Theme.chipsBlue
        case .trips, .straight: return Theme.drawMint
        case .flush, .fullHouse: return Theme.charmViolet
        case .quads, .straightFlush: return Theme.holdAmber
        case .royalFlush: return Theme.multCoral
        }
    }
}

/// Cute compact Balatro-style passive poker sticker ("Charm").
struct PokerCharm: Identifiable, Equatable {
    let id: String
    let label: String
    let icon: String
    let effect: String
    let color: Color

    static let pool: [PokerCharm] = [
        PokerCharm(id: "hearts_love", label: "HEARTS", icon: "heart.fill", effect: "+2 Mult per ♥", color: Theme.multCoral),
        PokerCharm(id: "face_fan", label: "FACES", icon: "crown.fill", effect: "+10 Chips per J/Q/K", color: Theme.holdAmber),
        PokerCharm(id: "pair_pop", label: "DUOS", icon: "sparkles", effect: "×2 Mult on Pair+", color: Theme.charmViolet),
        PokerCharm(id: "black_ink", label: "SPADE+", icon: "suit.spade.fill", effect: "+8 Chips per ♠/♣", color: Theme.chipsBlue),
        PokerCharm(id: "ace_spark", label: "ACES", icon: "star.fill", effect: "+4 Mult per Ace", color: Theme.holdAmber),
        PokerCharm(id: "mint_even", label: "EVENS", icon: "circle.grid.2x2.fill", effect: "+6 Chips per even", color: Theme.drawMint),
        PokerCharm(id: "red_rush", label: "CHERRY", icon: "suit.diamond.fill", effect: "+1 Mult per ♥/♦", color: Theme.multCoral),
        PokerCharm(id: "final_push", label: "CLUTCH", icon: "bolt.fill", effect: "+5 Mult last hand", color: Theme.charmViolet)
    ]
}

enum PokerPhase: Equatable {
    case playing
    case scoring
    case shop
    case gameOver
}

@MainActor
final class PokerEngine: ObservableObject {
    @Published var hand: [PlayingCard] = []
    @Published var charms: [PokerCharm] = []
    @Published var shopOptions: [PokerCharm] = []
    @Published var phase: PokerPhase = .playing

    @Published var stage: Int = 1
    @Published var stageScore: Int = 0
    @Published var stageTarget: Int = 100
    @Published var totalScore: Int = 0
    @Published var bestScore: Int = PokerStats.bestScore

    @Published var handsLeft: Int = 4
    @Published var drawsLeft: Int = 2

    @Published var liveChips: Int = 0
    @Published var liveMult: Double = 1.0
    @Published var activeCharmIndex: Int? = nil
    @Published var pops: [ScorePop] = []
    @Published var shakeTrigger: CGFloat = 0

    private var deck: [PlayingCard] = []
    private var scoringTask: Task<Void, Never>?

    init() {
        startNewRun(playSound: false)
    }

    var currentHandRank: PokerHandRank {
        Self.evaluate(hand)
    }

    func startNewRun(playSound: Bool = true) {
        scoringTask?.cancel()
        totalScore = 0
        charms = [PokerCharm.pool[0]] // Start with Hearts charm so every run feels lively right away!
        setupStage(1, playSound: playSound)
    }

    private func setupStage(_ num: Int, playSound: Bool) {
        stage = num
        stageScore = 0
        let targets = [100, 220, 400, 680, 1080, 1650, 2450]
        stageTarget = num <= targets.count ? targets[num - 1] : Int(Double(targets.last!) * pow(1.48, Double(num - targets.count)))
        handsLeft = 4
        drawsLeft = 2
        activeCharmIndex = nil
        pops = []
        phase = .playing
        deck = PlayingCard.fullDeck()
        dealFreshHand(playSound: playSound)
    }

    private func drawOne() -> PlayingCard {
        if deck.isEmpty {
            deck = PlayingCard.fullDeck()
        }
        var card = deck.removeLast()
        card.restingTilt = Double.random(in: -2.6...2.6)
        return card
    }

    private func dealFreshHand(playSound: Bool) {
        hand = (0..<5).map { _ in drawOne() }
        updatePreview()
        if playSound {
            SoundEngine.shared.playCardDeal(count: 5)
        }
    }

    private func updatePreview() {
        let rank = Self.evaluate(hand)
        liveChips = rank.baseChips
        liveMult = Double(rank.baseMult)
    }

    func toggleHold(_ index: Int) {
        guard phase == .playing, hand.indices.contains(index) else { return }
        hand[index].isHeld.toggle()
        SoundEngine.shared.playCardHold(held: hand[index].isHeld)
        withAnimation(Theme.squish) {
            hand[index].isBouncing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            guard let self, self.hand.indices.contains(index) else { return }
            self.hand[index].isBouncing = false
        }
    }

    /// Replace all unheld cards (if player didn't hold any, swaps all 5 for a fresh draw).
    func drawReplacements() {
        guard phase == .playing, drawsLeft > 0 else { return }
        let replaceIndices = hand.indices.filter { !hand[$0].isHeld }
        guard !replaceIndices.isEmpty else { return }

        drawsLeft -= 1
        SoundEngine.shared.playCardDeal(count: replaceIndices.count)

        for i in replaceIndices {
            var next = drawOne()
            next.isHeld = false
            next.isBouncing = true
            withAnimation(Theme.squish) {
                hand[i] = next
            }
        }
        updatePreview()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self else { return }
            for i in self.hand.indices {
                self.hand[i].isBouncing = false
            }
        }
    }

    func playHand() {
        guard phase == .playing else { return }
        phase = .scoring
        handsLeft -= 1
        pops = []
        activeCharmIndex = nil

        let snapshotHand = hand
        let snapshotCharms = charms
        let handRank = Self.evaluate(snapshotHand)
        let isLastHand = (handsLeft == 0)

        scoringTask?.cancel()
        scoringTask = Task { @MainActor in
            var chips = handRank.baseChips
            var mult = Double(handRank.baseMult)
            self.liveChips = chips
            self.liveMult = mult
            SoundEngine.shared.playChipTick(step: 0)
            try? await Task.sleep(nanoseconds: 120_000_000)

            // 1) Pop each card left-to-right to add its chip value
            for (idx, card) in snapshotHand.enumerated() {
                guard !Task.isCancelled else { return }
                let gain = card.chipValue
                chips += gain
                self.liveChips = chips

                withAnimation(Theme.pop) {
                    self.hand[idx].isBouncing = true
                }
                self.pushPop(ScorePop(text: "+\(gain)", color: Theme.chipsBlue, slotIndex: idx))
                SoundEngine.shared.playChipTick(step: idx + 1)

                try? await Task.sleep(nanoseconds: 95_000_000)
                withAnimation(.easeOut(duration: 0.12)) {
                    self.hand[idx].isBouncing = false
                }
            }

            // 2) Fire active Charms left-to-right
            for (cIdx, charm) in snapshotCharms.enumerated() {
                guard !Task.isCancelled else { return }
                let fx = Self.applyCharm(charm, hand: snapshotHand, rank: handRank, isLastHand: isLastHand)
                guard fx.triggered else { continue }

                withAnimation(Theme.pop) {
                    self.activeCharmIndex = cIdx
                }
                if fx.addChips > 0 {
                    chips += fx.addChips
                    self.liveChips = chips
                    self.pushPop(ScorePop(text: "+\(fx.addChips)", color: Theme.chipsBlue, slotIndex: -1))
                    SoundEngine.shared.playChipTick(step: 6)
                }
                if fx.addMult > 0 {
                    mult += Double(fx.addMult)
                    self.liveMult = mult
                    self.pushPop(ScorePop(text: "+\(fx.addMult)M", color: Theme.multCoral, slotIndex: -1))
                    SoundEngine.shared.playMultPop(step: cIdx + 1)
                    self.shakeTrigger += 1
                }
                if fx.timesMult > 1.0 {
                    mult *= fx.timesMult
                    self.liveMult = mult
                    self.pushPop(ScorePop(text: "×\(Int(fx.timesMult))!", color: Theme.charmViolet, slotIndex: -1))
                    SoundEngine.shared.playMultPop(step: cIdx + 4)
                    self.shakeTrigger += 1.4
                }
                try? await Task.sleep(nanoseconds: 210_000_000)
            }

            self.activeCharmIndex = nil
            let earned = Int((Double(chips) * mult).rounded())
            self.stageScore += earned
            self.totalScore += earned
            if self.totalScore > self.bestScore {
                self.bestScore = self.totalScore
                PokerStats.record(score: self.totalScore)
            }

            SoundEngine.shared.playCashOut()
            self.shakeTrigger += (earned >= 90 ? 1.8 : 0.9)
            self.pushPop(ScorePop(text: "+\(earned)!", color: Theme.holdAmber, slotIndex: -1))
            try? await Task.sleep(nanoseconds: 380_000_000)
            self.pops = []

            if self.stageScore >= self.stageTarget {
                SoundEngine.shared.playStageClear()
                self.openShop()
            } else if self.handsLeft <= 0 {
                SoundEngine.shared.playBust()
                self.phase = .gameOver
            } else {
                self.drawsLeft = 2
                self.phase = .playing
                self.dealFreshHand(playSound: true)
            }
        }
    }

    private func openShop() {
        let owned = Set(charms.map(\.id))
        let candidates = PokerCharm.pool.filter { !owned.contains($0.id) }.shuffled()
        shopOptions = Array(candidates.prefix(3))
        if shopOptions.isEmpty {
            setupStage(stage + 1, playSound: true)
        } else {
            phase = .shop
        }
    }

    func pickCharm(_ charm: PokerCharm) {
        guard phase == .shop else { return }
        SoundEngine.shared.playPickCharm()
        if charms.count >= 3 {
            charms.removeFirst()
        }
        charms.append(charm)
        setupStage(stage + 1, playSound: true)
    }

    func skipShop() {
        guard phase == .shop else { return }
        setupStage(stage + 1, playSound: true)
    }

    private func pushPop(_ pop: ScorePop) {
        pops.append(pop)
        if pops.count > 6 { pops.removeFirst() }
        let id = pop.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.pops.removeAll(where: { $0.id == id })
        }
    }

    // MARK: - Poker Hand Evaluator

    static func evaluate(_ cards: [PlayingCard]) -> PokerHandRank {
        guard cards.count == 5 else { return .highCard }
        let ranks = cards.map(\.rank).sorted()
        var freqMap: [Int: Int] = [:]
        for r in ranks { freqMap[r, default: 0] += 1 }
        let counts = freqMap.values.sorted(by: >)

        let isFlush = Set(cards.map(\.suit)).count == 1
        let uniqueRanks = Array(Set(ranks)).sorted()
        let isWheel = uniqueRanks == [2, 3, 4, 5, 14]
        let isNormalStraight = uniqueRanks.count == 5 && (uniqueRanks.last! - uniqueRanks.first! == 4)
        let isStraight = isNormalStraight || isWheel

        if isFlush && isStraight {
            return ranks == [10, 11, 12, 13, 14] ? .royalFlush : .straightFlush
        }
        if counts.first == 4 { return .quads }
        if counts == [3, 2] { return .fullHouse }
        if isFlush { return .flush }
        if isStraight { return .straight }
        if counts.first == 3 { return .trips }
        if counts == [2, 2, 1] { return .twoPair }
        if counts.first == 2 { return .pair }
        return .highCard
    }

    private struct CharmFX {
        var triggered: Bool { addChips > 0 || addMult > 0 || timesMult > 1.0 }
        var addChips: Int = 0
        var addMult: Int = 0
        var timesMult: Double = 1.0
    }

    private static func applyCharm(_ charm: PokerCharm, hand: [PlayingCard], rank: PokerHandRank, isLastHand: Bool) -> CharmFX {
        var fx = CharmFX()
        switch charm.id {
        case "hearts_love":
            fx.addMult = hand.filter { $0.suit == .hearts }.count * 2
        case "face_fan":
            fx.addChips = hand.filter { $0.rank >= 11 && $0.rank <= 13 }.count * 10
        case "pair_pop":
            if rank != .highCard { fx.timesMult = 2.0 }
        case "black_ink":
            fx.addChips = hand.filter { !$0.suit.isRed }.count * 8
        case "ace_spark":
            fx.addMult = hand.filter { $0.rank == 14 }.count * 4
        case "mint_even":
            fx.addChips = hand.filter { $0.rank <= 10 && $0.rank % 2 == 0 }.count * 6
        case "red_rush":
            fx.addMult = hand.filter { $0.suit.isRed }.count
        case "final_push":
            if isLastHand { fx.addMult = 5 }
        default:
            break
        }
        return fx
    }
}
