import SwiftUI

enum Species: String, Codable, Hashable, CaseIterable {
    case axolotl, chat, dragon, fantome

    var title: String {
        switch self {
        case .axolotl: return "Axolotl"
        case .chat: return "Chat"
        case .dragon: return "Dragon"
        case .fantome: return "Fantôme"
        }
    }

    var food: String {
        switch self {
        case .axolotl: return "🦐"
        case .chat: return "🐟"
        case .dragon: return "🌶️"
        case .fantome: return "🍬"
        }
    }

    var skin: String {
        switch self {
        case .axolotl: return "#FFB5C9"
        case .chat: return "#F6A95B"
        case .dragon: return "#7FD08A"
        case .fantome: return "#F4F1FF"
        }
    }

    var accent: String {
        switch self {
        case .axolotl: return "#ED547D"
        case .chat: return "#D9712B"
        case .dragon: return "#2F8F5B"
        case .fantome: return "#9C8CF0"
        }
    }
}

enum Accessory: String, Codable, Hashable, CaseIterable {
    case aucun, chapeau, lunettes, couronne, echarpe

    var title: String {
        switch self {
        case .aucun: return "Aucun"
        case .chapeau: return "Chapeau"
        case .lunettes: return "Lunettes"
        case .couronne: return "Couronne"
        case .echarpe: return "Écharpe"
        }
    }
}

struct PetLook: Codable, Hashable {
    var species: Species = .axolotl
    var accessory: Accessory = .aucun
    /// Couleurs imposées à distance. Sans elles, celles de l'animal.
    var skin: String?
    var accent: String?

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
