import SwiftUI

enum Species: String, Codable, Hashable, CaseIterable {
    case axolotl, chat, pingouin, dragon, fantome, panda, perso

    var title: String {
        switch self {
        case .axolotl: return "Axolotl"
        case .chat: return "Chat"
        case .dragon: return "Dragon"
        case .fantome: return "Fantôme"
        case .pingouin: return "Pingouin"
        case .panda: return "Panda roux"
        case .perso: return "Le tien"
        }
    }

    var food: String {
        switch self {
        case .axolotl: return "🦐"
        case .chat: return "🐟"
        case .dragon: return "🌶️"
        case .fantome: return "🍬"
        case .pingouin: return "🦑"
        case .panda: return "🍇"
        case .perso: return "🍪"
        }
    }

    var skin: String {
        switch self {
        case .axolotl: return "#FFB5C9"
        case .chat: return "#F6A95B"
        case .dragon: return "#7FD08A"
        case .fantome: return "#F4F1FF"
        case .pingouin: return "#5B78B8"
        case .panda: return "#E0733F"
        case .perso: return "#C9CFE0"
        }
    }

    var accent: String {
        switch self {
        case .axolotl: return "#ED547D"
        case .chat: return "#D9712B"
        case .dragon: return "#2F8F5B"
        case .fantome: return "#9C8CF0"
        case .pingouin: return "#F29A2E"
        case .panda: return "#8A3A22"
        case .perso: return "#6B7AA8"
        }
    }
}

enum Accessory: String, Codable, Hashable, CaseIterable {
    case aucun, echarpe, noeud, fleur, chapeau, lunettes, casque, couronne, aureole

    var title: String {
        switch self {
        case .aucun: return "Aucun"
        case .chapeau: return "Chapeau"
        case .lunettes: return "Lunettes"
        case .couronne: return "Couronne"
        case .echarpe: return "Écharpe"
        case .noeud: return "Nœud"
        case .fleur: return "Fleur"
        case .casque: return "Casque audio"
        case .aureole: return "Auréole"
        }
    }
}

struct PetLook: Codable, Hashable {
    var species: Species = .axolotl
    var accessory: Accessory = .aucun
    /// Couleurs imposées à distance. Sans elles, celles de l'animal.
    var skin: String?
    var accent: String?
    /// Le skin légendaire : un dégradé étoilé au lieu d'une couleur.
    var legend: Bool?

    var skinColor: Color { Color(hex: skin) ?? Color(hex: species.skin) ?? .pink }
    var accentColor: Color { Color(hex: accent) ?? Color(hex: species.accent) ?? .red }
}

extension Color {
    /// "#RRGGBB". Toute autre valeur donne nil.
    init?(hex: String?) {
        guard let hex, hex.count == 7, hex.hasPrefix("#"), let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
