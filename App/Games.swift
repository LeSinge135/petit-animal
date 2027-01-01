import SwiftUI

enum GameKind: String, CaseIterable, Identifiable {
    case pluie, bulles, memory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pluie: return "Pluie de snacks"
        case .bulles: return "Bulles"
        case .memory: return "Memory"
        }
    }

    var rule: String {
        switch self {
        case .pluie: return "Glisse ton doigt pour attraper à manger. Évite les cailloux : ils te coûtent 2 points."
        case .bulles: return "Touche les bulles de nourriture. Ne touche pas les bombes : elles te coûtent 2 points."
        case .memory: return "Retrouve les 6 paires en retournant le moins de cartes possible."
        }
    }

    var icon: String {
        switch self {
        case .pluie: return "🌧️"
        case .bulles: return "🫧"
        case .memory: return "🃏"
        }
    }

    /// Le memory compte les coups : moins il y en a, mieux c'est.
    var lowIsBest: Bool { self == .memory }

    /// De 0 à 5 portions.
    func reward(_ score: Int) -> Int {
        switch self {
        case .pluie: return score <= 0 ? 0 : min(5, max(1, score / 4))
        case .bulles: return score <= 0 ? 0 : min(5, max(1, score / 5))
        case .memory:
            switch score {
            case ...9: return 5
            case ...12: return 4
            case ...15: return 3
            case ...19: return 2
            default: return 1
            }
        }
    }

    private var key: String { "record_" + rawValue }

    var record: Int? { UserDefaults.standard.object(forKey: key) as? Int }

    /// Vrai si le score bat un record qui existait déjà.
    func keep(_ score: Int) -> Bool {
        let old = record
        let better = old.map { lowIsBest ? score < $0 : score > $0 } ?? true
        if better { UserDefaults.standard.set(score, forKey: key) }
        return better && old != nil
    }

    func says(_ score: Int) -> String {
        lowIsBest ? "\(score) coups" : "\(score) point" + (score > 1 ? "s" : "")
    }
}

private let ink = Color(red: 0.10, green: 0.22, blue: 0.32)
private let pink = Color(red: 0.93, green: 0.33, blue: 0.49)
private let snacks = ["🦐", "🐟", "🌶️", "🍬", "🍎", "🍩"]

/// Le menu des jeux, puis la partie, puis le gain.
struct GamesView: View {
    var look: PetLook
    var close: () -> Void

    private struct Gain {
        var score: Int
        var food: Int
        var coins: Int
        var mission: Bool
        var isRecord: Bool
    }

    @State private var game: GameKind?
    @State private var gain: Gain?
    @State private var round = 0

    init(look: PetLook, game: GameKind? = nil, close: @escaping () -> Void) {
        self.look = look
        self.close = close
        _game = State(initialValue: game)
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button { if game == nil { close() } else { leave() } } label: {
                    Image(systemName: game == nil ? "xmark" : "chevron.left")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.6), in: Circle())
                }
                .accessibilityLabel(game == nil ? "Fermer" : "Retour aux jeux")
                Spacer()
                Text(game?.title ?? "Mini-jeux").font(.system(.title2, design: .rounded).bold())
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 20)

            if let game, let gain {
                result(game, gain)
            } else if let game {
                Group {
                    if game == .memory {
                        MemoryGame { finish(game, $0) }
                    } else {
                        ArcadeGame(kind: game, look: look) { finish(game, $0) }
                    }
                }
                .id(round)
            } else {
                menu
            }
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(ink)
        .background(
            LinearGradient(colors: [Color(red: 0.99, green: 0.93, blue: 0.80), Color(red: 1.0, green: 0.78, blue: 0.70)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        )
        .environment(\.colorScheme, .light)
    }

    private var menu: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Pièces du jour : \(min(PetStore.coinsToday, PetStore.dailyCoins))/\(PetStore.dailyCoins). La nourriture est illimitée.")
                    .font(.subheadline)
                mission
                ForEach(GameKind.allCases) { kind in
                    Button { game = kind } label: {
                        HStack(spacing: 14) {
                            Text(kind.icon).font(.system(size: 40))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(kind.title).font(.headline)
                                Text(kind.record.map { "Record : " + kind.says($0) } ?? "Pas encore joué").font(.subheadline)
                            }
                            Spacer()
                            Image(systemName: "play.fill").foregroundStyle(pink)
                        }
                        .padding(16)
                        .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 20))
                    }
                }
            }
            .padding(20)
        }
    }

    private var mission: some View {
        let done = min(PetStore.gamesToday, PetStore.missionGames)
        let finished = done == PetStore.missionGames
        return HStack {
            Text(finished ? "Mission du jour réussie" : "Mission du jour : \(PetStore.missionGames) parties").font(.headline)
            Spacer()
            (finished ? Text("✅") : coinText(PetStore.missionCoins, color: ink, prefix: "\(done)/\(PetStore.missionGames) · "))
                .font(.subheadline.weight(.semibold))
        }
        .padding(16)
        .background(Color(red: 1.0, green: 0.85, blue: 0.38), in: RoundedRectangle(cornerRadius: 20))
    }

    private func result(_ game: GameKind, _ gain: Gain) -> some View {
        VStack(spacing: 16) {
            Spacer()
            PetView(look: look, mood: gain.food > 0 ? .playing : .hungry, size: 190)
            Text(game.says(gain.score)).font(.system(.largeTitle, design: .rounded).bold())
            if gain.isRecord { Text("Nouveau record !").font(.headline).foregroundStyle(pink) }
            (gain.food > 0 ? coinText(gain.coins, prefix: "+\(gain.food) \(look.species.food)   +") : Text("Rien attrapé cette fois")).font(.title2)
            if PetStore.coinsToday >= PetStore.dailyCoins {
                Text("Maximum de pièces atteint pour aujourd'hui")
            } else if gain.mission {
                Text("Mission du jour réussie : bonus de \(PetStore.missionCoins) pièces compris")
            }
            Spacer()
            Button { self.gain = nil; round += 1 } label: { Text("Rejouer").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.white)
            Button { close() } label: { Text("Aller le nourrir").frame(maxWidth: .infinity) }
                .buttonStyle(.bordered)
        }
        .font(.headline)
        .controlSize(.large)
        .tint(pink)
        .padding(24)
    }

    private func leave() {
        gain = nil
        game = nil
        round += 1
    }

    private func finish(_ game: GameKind, _ score: Int) {
        guard gain == nil else { return }
        let food = game.reward(score)
        // Pas de record pour une partie sans point.
        let isRecord = food > 0 && game.keep(score)
        let win = PetStore.won(food, isRecord: isRecord)
        gain = Gain(score: score, food: food, coins: win.coins, mission: win.mission, isRecord: isRecord)
        Task { await PetStore.push(PetStore.state()) }
    }
}

// MARK: Pluie et Bulles

@MainActor
final class ArcadeModel: ObservableObject {
    struct Item: Identifiable {
        let id: Int
        var x: CGFloat
        var y: CGFloat
        var speed: CGFloat
        var face: String
        var bad: Bool
    }

    static let length: TimeInterval = 30
    static let petSize: CGFloat = 96

    @Published var items: [Item] = []
    @Published var petX: CGFloat = 0.5
    @Published var score = 0
    @Published var left = ArcadeModel.length
    @Published var mood = PetMood.happy
    @Published var running = false

    private let kind: GameKind
    private var last: Date?
    private var nextItem: TimeInterval = 0
    private var moodEnds: TimeInterval = 0
    private var count = 0

    init(kind: GameKind) { self.kind = kind }

    func step(_ now: Date, in size: CGSize) {
        defer { last = now }
        guard running, size.height > 0, let last else { return }
        // Le pas est limité : si l'appli passe en arrière-plan, la partie attend.
        let dt = min(0.05, now.timeIntervalSince(last))
        left -= dt
        if left <= 0 {
            left = 0
            running = false
            return
        }
        if mood != .happy, left < moodEnds { mood = .happy }

        nextItem -= dt
        if nextItem <= 0 {
            spawn(size)
            let progress = 1 - left / Self.length
            nextItem = 0.75 - 0.4 * progress
        }

        let direction: CGFloat = kind == .pluie ? 1 : -1
        for i in items.indices { items[i].y += direction * items[i].speed * CGFloat(dt) }

        if kind == .pluie {
            let petY = size.height - Self.petSize * 0.6
            let caught = items.filter { abs($0.y - petY) < 40 && abs($0.x - petX) * size.width < 52 }
            for item in caught { take(item) }
            items.removeAll { $0.y > size.height + 40 }
        } else {
            items.removeAll { $0.y < -50 }
        }
    }

    func take(_ item: Item) {
        guard running, items.contains(where: { $0.id == item.id }) else { return }
        items.removeAll { $0.id == item.id }
        score = max(0, score + (item.bad ? -2 : 1))
        mood = item.bad ? .hungry : .eating
        moodEnds = left - 0.4
        UIImpactFeedbackGenerator(style: item.bad ? .heavy : .light).impactOccurred()
    }

    private func spawn(_ size: CGSize) {
        count += 1
        let bad = Double.random(in: 0..<1) < 0.22
        let faster = CGFloat(1 - left / Self.length) * 0.25
        items.append(Item(
            id: count,
            x: .random(in: 0.1...0.9),
            y: kind == .pluie ? -30 : size.height + 40,
            speed: size.height * (.random(in: 0.28...0.42) + faster),
            face: bad ? (kind == .pluie ? "🪨" : "💣") : snacks.randomElement() ?? "🦐",
            bad: bad
        ))
    }
}

struct ArcadeGame: View {
    var kind: GameKind
    var look: PetLook
    var finish: (Int) -> Void

    @StateObject private var model: ArcadeModel
    private let clock = Timer.publish(every: 1 / 60, on: .main, in: .common).autoconnect()

    init(kind: GameKind, look: PetLook, finish: @escaping (Int) -> Void) {
        self.kind = kind
        self.look = look
        self.finish = finish
        _model = StateObject(wrappedValue: ArcadeModel(kind: kind))
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(kind.says(model.score))
                Spacer()
                Text("\(Int(model.left.rounded(.up))) s").monospacedDigit()
            }
            .font(.headline)
            .padding(.horizontal, 24)

            GeometryReader { space in
                ZStack {
                    Color.clear.contentShape(Rectangle())
                    ForEach(model.items) { item in
                        face(item).position(x: item.x * space.size.width, y: item.y)
                    }
                    if kind == .pluie {
                        PetView(look: look, mood: model.mood, size: ArcadeModel.petSize)
                            .position(x: model.petX * space.size.width, y: space.size.height - ArcadeModel.petSize * 0.5)
                            .allowsHitTesting(false)
                    }
                    if !model.running && model.left == ArcadeModel.length { intro }
                }
                .clipped()
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { drag in
                        guard kind == .pluie, space.size.width > 0 else { return }
                        model.petX = min(0.9, max(0.1, drag.location.x / space.size.width))
                    },
                    including: kind == .pluie ? .all : .subviews
                )
                .onReceive(clock) { model.step($0, in: space.size) }
            }
        }
        .onChange(of: model.running) { _, running in if !running { finish(model.score) } }
        #if DEBUG
        .onAppear { if UserDefaults.standard.bool(forKey: "autostart") { model.running = true } }
        #endif
    }

    @ViewBuilder
    private func face(_ item: ArcadeModel.Item) -> some View {
        if kind == .pluie {
            Text(item.face).font(.system(size: 38))
        } else {
            Text(item.face)
                .font(.system(size: 34))
                .frame(width: 70, height: 70)
                .background(Circle().fill(.white.opacity(0.5)))
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .contentShape(Circle())
                .onTapGesture { model.take(item) }
        }
    }

    private var intro: some View { Intro(text: kind.rule) { model.running = true } }
}

struct Intro: View {
    var text: String
    var start: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text(text).font(.title3).multilineTextAlignment(.center)
            Button(action: start) { Text("C'est parti").font(.headline).frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .foregroundStyle(.white)
                .tint(pink)
        }
        .padding(24)
        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
        .padding(24)
    }
}

// MARK: Memory

struct MemoryGame: View {
    var finish: (Int) -> Void

    private struct Card: Identifiable {
        let id: Int
        let face: String
        var up = false
        var found = false
    }

    @State private var cards = (snacks + snacks).shuffled().enumerated().map { Card(id: $0.offset, face: $0.element) }
    @State private var moves = 0
    @State private var waiting = false

    var body: some View {
        VStack(spacing: 16) {
            Text("\(moves) coup" + (moves > 1 ? "s" : "")).font(.headline)
            Text(GameKind.memory.rule).font(.subheadline).multilineTextAlignment(.center)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(cards) { card in
                    Button { flip(card.id) } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18).fill(card.up || card.found ? Color.white : pink)
                            Text(card.up || card.found ? card.face : "?")
                                .font(.system(size: 42, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .frame(height: 104)
                        .opacity(card.found ? 0.55 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(card.up || card.found ? card.face : "Carte \(card.id + 1), cachée")
                }
            }
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func flip(_ id: Int) {
        guard !waiting, !cards[id].up, !cards[id].found else { return }
        withAnimation(.easeOut(duration: 0.15)) { cards[id].up = true }
        let open = cards.filter(\.up)
        guard open.count == 2 else { return }
        moves += 1
        waiting = true
        let match = open[0].face == open[1].face
        Task {
            try? await Task.sleep(nanoseconds: match ? 350_000_000 : 800_000_000)
            withAnimation(.easeOut(duration: 0.15)) {
                for card in open {
                    cards[card.id].up = false
                    cards[card.id].found = match
                }
            }
            waiting = false
            if cards.allSatisfy(\.found) { finish(moves) }
        }
    }
}
