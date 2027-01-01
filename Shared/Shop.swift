import Foundation

/// Une teinte remplace les couleurs de l'animal, quel qu'il soit.
enum Tint: String, CaseIterable {
    case origine, menthe, lavande, braise, bonbon, or, galaxie

    var title: String {
        switch self {
        case .origine: return "D'origine"
        case .menthe: return "Menthe"
        case .lavande: return "Lavande"
        case .braise: return "Braise"
        case .bonbon: return "Bonbon"
        case .or: return "Or"
        case .galaxie: return "Galaxie"
        }
    }

    var colors: (skin: String, accent: String)? {
        switch self {
        case .origine: return nil
        case .menthe: return ("#A8EBD3", "#2BA584")
        case .lavande: return ("#CDB9FF", "#7B5BD6")
        case .braise: return ("#FF9A78", "#C93A22")
        case .bonbon: return ("#FFA6DF", "#2FA9D6")
        case .or: return ("#FFD35A", "#C98A00")
        case .galaxie: return ("#BD94FF", "#5B3FD6")
        }
    }
}

enum Rarity: String, CaseIterable {
    case basique = "Basique", rare = "Rare", epique = "Épique", legendaire = "Légendaire"

    /// Les chances dans un coffre, sur 100. Elles sont affichées dans la boutique.
    var chance: Int {
        switch self {
        case .basique: return 70
        case .rare: return 25
        case .epique: return 4
        case .legendaire: return 1
        }
    }
}

/// Une caisse s'ouvre avec les pièces gagnées en jouant. Il ne doit jamais
/// être vendue en argent réel, ni les pièces tant que les caisses existent.
@MainActor
enum Chest {
    static let refund = 40

    /// Chaque caisse donne aussi 1 éclat. On échange ses éclats contre un objet exclusif au choix.
    private(set) static var shards: Int {
        get { UserDefaults.standard.integer(forKey: "shards") }
        set { UserDefaults.standard.set(max(0, newValue), forKey: "shards") }
    }

    static func trade(_ item: ShopItem) -> Bool {
        guard let cost = item.shardCost, !item.isOwned, shards >= cost else { return false }
        shards -= cost
        item.keep()
        return true
    }

    /// 0 dans remote.json retire les coffres de la boutique.
    static var price: Int { min(9999, max(0, RemoteConfig.saved.chestPrice ?? 80)) }

    enum Prize: Hashable {
        case item(ShopItem, Rarity)
        case coins(Int, Rarity)
    }

    static func open() -> Prize? {
        guard PetStore.spend(price) else { return nil }
        var roll = Int.random(in: 0..<100)
        var rarity = Rarity.basique
        for value in Rarity.allCases {
            rarity = value
            if roll < value.chance { break }
            roll -= value.chance
        }
        shards += 1
        let left = ShopItem.collection.filter { $0.rarity == rarity && !$0.isOwned }
        guard let item = left.randomElement() else {
            PetStore.give(refund)
            return .coins(refund, rarity)
        }
        item.keep()
        return .item(item, rarity)
    }
}

/// Tout ce que la boutique vend, contre des pièces gagnées en jouant.
enum ShopItem: Hashable, Identifiable {
    case species(Species)
    case accessory(Accessory)
    case tint(Tint)

    static let animals = Species.allCases.map(ShopItem.species)
    static let accessories = Accessory.allCases.map(ShopItem.accessory)
    static let tints = Tint.allCases.map(ShopItem.tint)
    /// Tout ce que les caisses peuvent contenir.
    static let collection = (accessories + tints).filter { $0.rarity != nil }

    /// Ces objets ne sont pas en boutique : on ne les trouve que dans les caisses.
    var isExclusive: Bool {
        switch self {
        case .accessory(.aureole), .tint(.bonbon), .tint(.or), .tint(.galaxie): return true
        default: return false
        }
    }

    /// Le nom utilisé aussi dans `prices` de remote.json.
    var id: String {
        switch self {
        case .species(let value): return value.rawValue
        case .accessory(let value): return value.rawValue
        case .tint(let value): return value.rawValue
        }
    }

    var title: String {
        switch self {
        case .species(let value): return value.title
        case .accessory(let value): return value.title
        case .tint(let value): return value.title
        }
    }

    private var standardPrice: Int {
        switch self {
        case .species(.axolotl), .accessory(.aucun), .tint(.origine): return 0
        case .species(.chat): return 150
        case .species(.pingouin): return 200
        case .species(.dragon), .species(.fantome): return 300
        case .species(.panda): return 450
        case .species(.perso): return 1000
        case .accessory(.echarpe), .accessory(.noeud), .accessory(.fleur): return 60
        case .accessory(.chapeau), .accessory(.lunettes): return 90
        case .accessory(.casque): return 120
        case .accessory(.couronne), .accessory(.aureole): return 250
        case .tint(.or): return 400
        case .tint(.galaxie): return 1500
        case .tint: return 120
        }
    }

    /// Un animal mort se rachète à moitié prix, sans limite de temps.
    var isHalfPrice: Bool { (Self.defaults.stringArray(forKey: "lost") ?? []).contains(id) }

    var price: Int { isHalfPrice ? (fullPrice + 1) / 2 : fullPrice }

    var fullPrice: Int {
        guard standardPrice > 0, !isExclusive else { return standardPrice }
        return min(9999, max(0, RemoteConfig.saved.prices?[id] ?? standardPrice))
    }

    /// Les articles gratuits et les animaux ne sont pas dans les coffres.
    var rarity: Rarity? {
        switch self {
        case .species, .accessory(.aucun), .tint(.origine): return nil
        case .accessory(.echarpe), .accessory(.noeud), .accessory(.fleur), .tint(.menthe), .tint(.lavande): return .basique
        case .accessory(.chapeau), .accessory(.lunettes), .accessory(.casque), .tint(.braise), .tint(.bonbon): return .rare
        case .accessory(.couronne), .accessory(.aureole), .tint(.or): return .epique
        case .tint(.galaxie): return .legendaire
        }
    }

    private var slot: String {
        switch self {
        case .species: return "species"
        case .accessory: return "accessory"
        case .tint: return "tint"
        }
    }

    private static let defaults = UserDefaults.standard

    var isWorn: Bool {
        guard let worn = Self.defaults.string(forKey: slot) else { return standardPrice == 0 }
        return worn == id
    }

    var isOwned: Bool {
        price == 0 || isWorn || (Self.defaults.stringArray(forKey: "owned") ?? []).contains(id)
    }

    /// Ce que l'on porte nous appartient déjà, même si on l'a eu avant la boutique.
    func wear() {
        keepWorn()
        Self.defaults.set(id, forKey: slot)
        own(id)
    }

    /// Le prix en éclats des objets introuvables en boutique.
    var shardCost: Int? {
        guard isExclusive else { return nil }
        switch rarity {
        case .legendaire: return 50
        case .epique: return 25
        default: return 10
        }
    }

    /// Range l'article sans le mettre.
    func keep() { own(id) }

    /// Un animal mort n'est plus à nous. Ne vaut que pour ce qui s'achète en pièces.
    func lose() {
        let owned = Self.defaults.stringArray(forKey: "owned") ?? []
        Self.defaults.set(owned.filter { $0 != id }, forKey: "owned")
        if isWorn { Self.defaults.removeObject(forKey: slot) }
        if fullPrice > 0, !isHalfPrice {
            Self.defaults.set((Self.defaults.stringArray(forKey: "lost") ?? []) + [id], forKey: "lost")
        }
    }

    private func keepWorn() {
        if let worn = Self.defaults.string(forKey: slot) { own(worn) }
    }

    private func own(_ id: String) {
        if let lost = Self.defaults.stringArray(forKey: "lost"), lost.contains(id) {
            Self.defaults.set(lost.filter { $0 != id }, forKey: "lost")
        }
        var owned = Self.defaults.stringArray(forKey: "owned") ?? []
        guard !owned.contains(id) else { return }
        owned.append(id)
        Self.defaults.set(owned, forKey: "owned")
    }

    @MainActor
    func buy() -> Bool {
        guard !isOwned, !isExclusive, PetStore.spend(price) else { return false }
        wear()
        return true
    }
}
