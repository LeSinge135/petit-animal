import SwiftUI

/// Une pièce dorée et un nombre.
func coinText(_ count: Int, color: Color = Color(red: 0.80, green: 0.50, blue: 0.0), prefix: String = "") -> Text {
    Text(prefix + "\(count) ") + Text(Image(systemName: "star.circle.fill")).foregroundStyle(color)
}

/// L'écran montré quand l'animal est mort de faim.
struct GoodbyeView: View {
    var species: Species
    var name: String
    var close: () -> Void
    var shop: () -> Void

    private var isFree: Bool { ShopItem.species(species).price == 0 }

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            PetView(look: PetLook(species: species), mood: .asleep, size: 200).saturation(0).opacity(0.7)
            Text("\(name) est mort de faim").font(.system(.title, design: .rounded).bold())
            Text(isFree
                 ? "Un nouvel axolotl t'attend. Il compte sur toi."
                 : "Tu as perdu ton animal : \(species.title.lowercased()). Tu peux le racheter à moitié prix, pour \(ShopItem.species(species).price) pièces, ou repartir avec un axolotl. Tes accessoires et tes skins sont toujours là.")
                .multilineTextAlignment(.center)
            Spacer()
            Button(action: close) { Text("Accueillir un axolotl").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(.white)
            if !isFree {
                Button(action: shop) { Text("Aller à la boutique").frame(maxWidth: .infinity) }.buttonStyle(.bordered)
            }
        }
        .font(.headline)
        .controlSize(.large)
        .tint(Color(red: 0.93, green: 0.33, blue: 0.49))
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color(red: 0.10, green: 0.22, blue: 0.32))
        .background(Color(red: 0.87, green: 0.90, blue: 0.94).ignoresSafeArea())
    }
}
