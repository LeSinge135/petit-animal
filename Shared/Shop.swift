import Foundation

/// Une teinte remplace les couleurs de l'animal, quel qu'il soit.
enum Tint: String, CaseIterable {
    case origine, menthe, lavande, braise, or

    var title: String {
        switch self {
        case .origine: return "D'origine"
        case .menthe: return "Menthe"
        case .lavande: return "Lavande"
        case .braise: return "Braise"
        case .or: return "Or"
        }
    }

    var colors: (skin: String, accent: String)? {
        switch self {
        case .origine: return nil
        case .menthe: return ("#A8EBD3", "#2BA584")
        case .lavande: return ("#CDB9FF", "#7B5BD6")
        case .braise: return ("#FF9A78", "#C93A22")
        case .or: return ("#FFD35A", "#C98A00")
        }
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
        case .species(.dragon), .species(.fantome): return 300
        case .accessory(.echarpe): return 60
        case .accessory(.chapeau), .accessory(.lunettes): return 90
        case .accessory(.couronne): return 250
        case .tint(.or): return 400
        case .tint: return 120
        }
    }

    var price: Int {
        guard standardPrice > 0 else { return 0 }
        return min(9999, max(0, RemoteConfig.saved.prices?[id] ?? standardPrice))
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

    /// Un animal mort n'est plus à nous. Ne vaut que pour ce qui s'achète en pièces.
    func lose() {
        let owned = Self.defaults.stringArray(forKey: "owned") ?? []
        Self.defaults.set(owned.filter { $0 != id }, forKey: "owned")
        if isWorn { Self.defaults.removeObject(forKey: slot) }
    }

    private func keepWorn() {
        if let worn = Self.defaults.string(forKey: slot) { own(worn) }
    }

    private func own(_ id: String) {
        var owned = Self.defaults.stringArray(forKey: "owned") ?? []
        guard !owned.contains(id) else { return }
        owned.append(id)
        Self.defaults.set(owned, forKey: "owned")
    }

    @MainActor
    func buy() -> Bool {
        guard !isOwned, PetStore.spend(price) else { return false }
        wear()
        return true
    }
}
