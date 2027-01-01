import Foundation

/// Les réglages lus dans remote.json sur GitHub. Chaque champ est facultatif.
struct RemoteConfig: Codable {
    /// À augmenter pour imposer `species` et `accessory` à la place du choix fait dans l'appli.
    var revision: Int?
    var species: String?
    var accessory: String?
    var skin: String?
    var accent: String?
    var waterTop: String?
    var waterBottom: String?
    var hungryHours: Double?
    var boredHours: Double?
    /// Portions offertes chaque jour, et part du ventre remplie par une portion (0 à 1).
    var dailyFood: Int?
    var mealSize: Double?
    /// Pièces par portion gagnée, et prix de la boutique par article.
    var coinsPerPortion: Int?
    /// Le plus de pièces qu'on peut gagner en un jour. La nourriture, elle, n'a pas de plafond.
    var dailyCoins: Int?
    var missionCoins: Int?
    var recordCoins: Int?
    var prices: [String: Int]?
    /// Prix d'un coffre en pièces, 0 pour les retirer.
    var chestPrice: Int?
    /// Le nom du skin annoncé en boutique. Vide, la case disparaît.
    var soon: String?
    /// Heures passées le ventre vide avant que l'animal meure. 24 au minimum.
    var deathHours: Double?
    var sleepFrom: Int?
    var sleepTo: Int?
    var phrases: [String: String]?

    private static let key = "remoteConfig"
    private static let url = URL(string: "https://raw.githubusercontent.com/LeSinge135/petit-animal/axolotl/remote.json")!

    static var saved: RemoteConfig {
        guard let data = UserDefaults.standard.data(forKey: key),
              let config = try? JSONDecoder().decode(RemoteConfig.self, from: data) else { return RemoteConfig() }
        return config
    }

    /// Sans réseau ou avec un fichier abîmé, les derniers réglages valides restent.
    static func refresh() async {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, data.count < 65_536,
              let config = try? JSONDecoder().decode(RemoteConfig.self, from: data) else { return }
        let defaults = UserDefaults.standard
        defaults.set(data, forKey: key)
        let revision = config.revision ?? 0
        guard revision != defaults.integer(forKey: "revision") else { return }
        defaults.set(revision, forKey: "revision")
        if let value = config.species, let species = Species(rawValue: value), species != .perso { ShopItem.species(species).wear() }
        if let value = config.accessory, let accessory = Accessory(rawValue: value) { ShopItem.accessory(accessory).wear() }
    }

    func hours(_ value: Double?, or standard: Double) -> TimeInterval {
        min(72, max(0.5, value ?? standard)) * 3600
    }

    func isNight(_ hour: Int) -> Bool {
        let from = sleepFrom ?? 23, to = sleepTo ?? 7
        return from <= to ? (hour >= from && hour < to) : (hour >= from || hour < to)
    }

    func phrase(_ mood: PetMood) -> String {
        guard let text = phrases?[mood.rawValue], !text.isEmpty else { return mood.text }
        return String(text.prefix(28))
    }
}
