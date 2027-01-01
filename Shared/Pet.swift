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

    /// Le gain d'un mini-jeu. Jouer remonte aussi le moral.
    static func won(_ portions: Int) async {
        let now = Date()
        food += portions
        save("joy", state(now: now).joy + 0.15, now)
        await push(state())
    }

    /// Un petit cadeau par jour, pour ne jamais rester bloqué sans nourriture.
    static func claimDaily(now: Date = Date()) -> Int {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: now)
        let day = "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
        guard defaults.string(forKey: "giftDay") != day else { return 0 }
        defaults.set(day, forKey: "giftDay")
        let before = food
        food += min(10, max(0, RemoteConfig.saved.dailyFood ?? 2))
        return food - before
    }

    static var look: PetLook {
        let config = RemoteConfig.saved
        return PetLook(
            species: Species(rawValue: defaults.string(forKey: "species") ?? "") ?? .axolotl,
            accessory: Accessory(rawValue: defaults.string(forKey: "accessory") ?? "") ?? .aucun,
            skin: config.skin,
            accent: config.accent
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
    static func start() async throws {
        await stop()
        _ = try Activity.request(attributes: PetAttributes(name: name), content: content(state()), pushType: nil)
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
