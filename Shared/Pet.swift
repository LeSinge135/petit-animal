import ActivityKit
import AppIntents
import Foundation

enum PetAction: String, Codable, Hashable {
    case none, eat, play
}

enum PetMood: String, CaseIterable {
    case happy, hungry, bored, asleep, eating, playing

    var text: String {
        switch self {
        case .happy: return "Tout va bien"
        case .hungry: return "J'ai faim !"
        case .bored: return "Je m'ennuie…"
        case .asleep: return "Chut, je dors"
        case .eating: return "Miam !"
        case .playing: return "Youpi !"
        }
    }

    var symbol: String {
        switch self {
        case .happy: return "heart.fill"
        case .hungry: return "fork.knife"
        case .bored: return "gamecontroller.fill"
        case .asleep: return "moon.zzz.fill"
        case .eating: return "fish.fill"
        case .playing: return "sparkles"
        }
    }
}

struct PetAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var fullness: Double
        var joy: Double
        var asleep: Bool
        var action: PetAction
        var look: PetLook
        var text: String
        var hungryText: String
        var food: Int

        /// `stale` devient vrai quand l'heure du prochain repas est passée.
        func mood(stale: Bool = false) -> PetMood {
            if action == .eat { return .eating }
            if action == .play { return .playing }
            if asleep { return .asleep }
            if stale || fullness < 0.3 { return .hungry }
            if joy < 0.3 { return .bored }
            return .happy
        }

        func says(stale: Bool) -> String { mood(stale: stale) == .hungry ? hungryText : text }
    }

    var name: String
    /// La petite version de l'image personnalisée. Le tout doit tenir dans 4 Ko.
    var photo: Data?
}

/// L'état de l'animal. Il vit dans l'appli : les boutons de l'île
/// passent par des LiveActivityIntent, qui s'exécutent dans l'appli.
@MainActor
enum PetStore {
    private static let defaults = UserDefaults.standard
    private static var emptyAfter: TimeInterval { RemoteConfig.saved.hours(RemoteConfig.saved.hungryHours, or: 8) }
    private static var sadAfter: TimeInterval { RemoteConfig.saved.hours(RemoteConfig.saved.boredHours, or: 10) }

    static var name: String {
        get { defaults.string(forKey: "name") ?? "Axo" }
        set { defaults.set(newValue, forKey: "name") }
    }

    // MARK: Nourriture

    static let maxFood = 30
    static let isFull = 0.95

    private(set) static var food: Int {
        get { defaults.object(forKey: "food") as? Int ?? 3 }
        set { defaults.set(min(maxFood, max(0, newValue)), forKey: "food") }
    }

    // MARK: Faim et mort

    /// L'heure à laquelle le ventre descend à `level`.
    private static func date(reaching level: Double, now: Date) -> Date {
        _ = state(now: now)
        let since = defaults.object(forKey: "fullnessDate") as? Date ?? now
        return since.addingTimeInterval((defaults.double(forKey: "fullness") - level) * emptyAfter)
    }

    static func hungryDate(now: Date = Date()) -> Date { date(reaching: 0.3, now: now) }

    static func deathDate(now: Date = Date()) -> Date {
        // Le compte ne part jamais d'avant l'installation de cette règle.
        let rule: Date
        if let known = defaults.object(forKey: "deathRuleSince") as? Date { rule = known } else {
            defaults.set(now, forKey: "deathRuleSince")
            rule = now
        }
        let hours = min(720, max(24, RemoteConfig.saved.deathHours ?? 72))
        return max(date(reaching: 0, now: now), rule).addingTimeInterval(hours * 3600)
    }

    /// Si l'animal est mort, le retire et laisse sa place à un axolotl en forme.
    /// `deadSpecies` reste enregistré jusqu'à ce que l'écran d'adieu soit fermé.
    @discardableResult
    static func checkDeath(now: Date = Date()) -> Bool {
        guard now >= deathDate(now: now) else { return false }
        let species = look.species
        defaults.set(species.rawValue, forKey: "deadSpecies")
        ShopItem.species(species).lose()
        save("fullness", 0.6, now)
        save("joy", 0.7, now)
        return true
    }

    #if DEBUG
    /// Pour les captures : un chat oublié depuis 10 jours.
    static func starve() {
        let past = Date().addingTimeInterval(-10 * 24 * 3600)
        ShopItem.species(.chat).wear()
        save("fullness", 0.2, past)
        defaults.set(past, forKey: "deathRuleSince")
    }
    #endif

    // MARK: Pièces

    private(set) static var coins: Int {
        get { defaults.integer(forKey: "coins") }
        set { defaults.set(min(99_999, max(0, newValue)), forKey: "coins") }
    }

    static func spend(_ price: Int) -> Bool {
        guard price > 0, coins >= price else { return false }
        coins -= price
        return true
    }

    static func give(_ count: Int) { coins += max(0, count) }

    static let missionGames = 3
    static var missionCoins: Int { min(500, max(0, RemoteConfig.saved.missionCoins ?? 15)) }
    static var recordCoins: Int { min(500, max(0, RemoteConfig.saved.recordCoins ?? 5)) }

    private static func dayName(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    static var dailyCoins: Int { min(9999, max(0, RemoteConfig.saved.dailyCoins ?? 60)) }

    static var coinsToday: Int {
        defaults.string(forKey: "gamesDay") == dayName(Date()) ? defaults.integer(forKey: "coinsToday") : 0
    }

    /// Les parties gagnantes d'aujourd'hui.
    static var gamesToday: Int {
        defaults.string(forKey: "gamesDay") == dayName(Date()) ? defaults.integer(forKey: "gamesCount") : 0
    }

    /// Le gain d'un mini-jeu, en pièces. Jouer remonte aussi le moral.
    static func won(_ portions: Int, isRecord: Bool) -> (coins: Int, mission: Bool) {
        let now = Date()
        save("joy", state(now: now).joy + 0.15, now)
        guard portions > 0 else { return (0, false) }
        food += portions
        let played = gamesToday + 1, earned = coinsToday
        defaults.set(dayName(now), forKey: "gamesDay")
        defaults.set(played, forKey: "gamesCount")
        let mission = played == missionGames
        let wanted = portions * min(50, max(1, RemoteConfig.saved.coinsPerPortion ?? 2))
            + (isRecord ? recordCoins : 0) + (mission ? missionCoins : 0)
        let gain = min(wanted, max(0, dailyCoins - earned))
        defaults.set(earned + gain, forKey: "coinsToday")
        coins += gain
        return (gain, mission)
    }

    /// Un petit cadeau par jour, pour ne jamais rester bloqué sans nourriture.
    static func claimDaily(now: Date = Date()) -> Int {
        let day = dayName(now)
        guard defaults.string(forKey: "giftDay") != day else { return 0 }
        defaults.set(day, forKey: "giftDay")
        let before = food
        food += min(10, max(0, RemoteConfig.saved.dailyFood ?? 0))
        return food - before
    }

    static var look: PetLook {
        let config = RemoteConfig.saved
        let worn = Tint(rawValue: defaults.string(forKey: "tint") ?? "")
        let tint = worn?.colors
        return PetLook(
            species: Species(rawValue: defaults.string(forKey: "species") ?? "") ?? .axolotl,
            accessory: Accessory(rawValue: defaults.string(forKey: "accessory") ?? "") ?? .aucun,
            skin: config.skin ?? tint?.skin,
            accent: config.accent ?? tint?.accent,
            legend: config.skin == nil && worn == .galaxie
        )
    }

    static func state(action: PetAction = .none, now: Date = Date()) -> PetAttributes.ContentState {
        let hour = Calendar.current.component(.hour, from: now)
        let config = RemoteConfig.saved
        var state = PetAttributes.ContentState(
            fullness: level("fullness", start: 0.6, lasts: emptyAfter, now: now),
            joy: level("joy", start: 0.7, lasts: sadAfter, now: now),
            asleep: config.isNight(hour),
            action: action,
            look: look,
            text: "",
            hungryText: config.phrase(.hungry),
            food: food
        )
        state.text = config.phrase(state.mood())
        return state
    }

    private static func level(_ key: String, start: Double, lasts: TimeInterval, now: Date) -> Double {
        guard let since = defaults.object(forKey: key + "Date") as? Date else {
            defaults.set(start, forKey: key)
            defaults.set(now, forKey: key + "Date")
            return start
        }
        let gone = max(0, now.timeIntervalSince(since)) / lasts
        return min(1, max(0, defaults.double(forKey: key) - gone))
    }

    private static func save(_ key: String, _ value: Double, _ now: Date) {
        defaults.set(min(1, max(0, value)), forKey: key)
        defaults.set(now, forKey: key + "Date")
    }

    /// Nourrit ou amuse l'animal, montre sa réaction 2 secondes, puis revient au calme.
    static func act(_ action: PetAction) async {
        let now = Date()
        if checkDeath(now: now) {
            await push(state())
            return
        }
        defer { Reminders.schedule() }
        let before = state(now: now)
        switch action {
        case .eat:
            guard food > 0, before.fullness < isFull else {
                var refusal = before
                refusal.text = food > 0 ? "Je n'ai plus faim" : "Il n'y a plus rien !"
                await push(refusal)
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                await push(state())
                return
            }
            food -= 1
            save("fullness", before.fullness + min(1, max(0.05, RemoteConfig.saved.mealSize ?? 0.2)), now)
        case .play:
            save("joy", before.joy + 0.35, now)
            save("fullness", before.fullness - 0.05, now)
        case .none:
            break
        }
        await push(state(action: action))
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await push(state())
    }

    // MARK: Dynamic Island

    static var isLive: Bool {
        Activity<PetAttributes>.activities.contains { $0.activityState == .active || $0.activityState == .stale }
    }

    private static func content(_ state: PetAttributes.ContentState) -> ActivityContent<PetAttributes.ContentState> {
        let untilHungry = (state.fullness - 0.3) * emptyAfter
        return ActivityContent(state: state, staleDate: untilHungry > 0 ? Date().addingTimeInterval(untilHungry) : nil)
    }

    static func push(_ state: PetAttributes.ContentState) async {
        for activity in Activity<PetAttributes>.activities {
            await activity.update(content(state))
        }
    }

    /// iOS arrête une activité au bout de 8 h : on repart donc de zéro à chaque lancement.
    private static var photo: Data? { look.species == .perso ? defaults.data(forKey: "persoMini") : nil }

    /// L'image est fixée au lancement de l'activité : si elle change, il faut la relancer.
    static var photoChanged: Bool { Activity<PetAttributes>.activities.contains { $0.attributes.photo != photo } }

    static func start() async throws {
        await stop()
        _ = try Activity.request(attributes: PetAttributes(name: name, photo: photo), content: content(state()), pushType: nil)
        defaults.set(Date(), forKey: "liveSince")
    }

    static func stop() async {
        for activity in Activity<PetAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    static var liveIsOld: Bool {
        guard let since = defaults.object(forKey: "liveSince") as? Date else { return true }
        return Date().timeIntervalSince(since) > 3600
    }
}

struct FeedPetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Nourrir"

    func perform() async throws -> some IntentResult {
        await PetStore.act(.eat)
        return .result()
    }
}

struct PlayPetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Câlin"

    func perform() async throws -> some IntentResult {
        await PetStore.act(.play)
        return .result()
    }
}
