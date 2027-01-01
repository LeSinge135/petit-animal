import SwiftUI

struct ShopView: View {
    var close: () -> Void

    @AppStorage("coins") private var coins = 0
    @State private var look = PetStore.look
    @State private var wanted: ShopItem?
    @State private var missing: Int?

    private let ink = Color(red: 0.10, green: 0.22, blue: 0.32)
    private let pink = Color(red: 0.93, green: 0.33, blue: 0.49)
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Button(action: close) {
                    Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
                        .background(.white.opacity(0.6), in: Circle())
                }
                .accessibilityLabel("Fermer")
                Spacer()
                Text("Boutique").font(.system(.title2, design: .rounded).bold())
                Spacer()
                coinText(coins).font(.headline).monospacedDigit().frame(minWidth: 44)
            }
            .padding(.horizontal, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    section("Animaux", ShopItem.animals)
                    section("Accessoires", ShopItem.accessories)
                    section("Skins", ShopItem.tints)
                }
                .padding(20)
            }
        }
        .padding(.top, 8)
        .foregroundStyle(ink)
        .background(
            LinearGradient(colors: [Color(red: 0.91, green: 0.89, blue: 1.0), Color(red: 0.74, green: 0.80, blue: 0.98)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        )
        .environment(\.colorScheme, .light)
        .alert(wanted.map { "Acheter « \($0.title) » ?" } ?? "", isPresented: .init(get: { wanted != nil }, set: { if !$0 { wanted = nil } }), presenting: wanted) { item in
            Button("Acheter pour \(item.price) pièces") {
                if item.buy() { refresh() }
            }
            Button("Annuler", role: .cancel) {}
        } message: { item in
            Text("Il te restera \(max(0, coins - item.price)) pièces." + (ShopItem.animals.contains(item) ? " S'il meurt de faim, il faudra le racheter." : ""))
        }
        .alert("Pas assez de pièces", isPresented: .init(get: { missing != nil }, set: { if !$0 { missing = nil } }), presenting: missing) { _ in
            Button("OK", role: .cancel) {}
        } message: { count in
            Text("Il t'en manque \(count). Tu en gagnes dans les mini-jeux.")
        }
    }

    private func section(_ title: String, _ items: [ShopItem]) -> some View {
        Group {
            Text(title).font(.title3.bold()).padding(.top, 8).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: 12) { ForEach(items) { tile($0) } }
        }
    }

    private func tile(_ item: ShopItem) -> some View {
        Button { tap(item) } label: {
            VStack(spacing: 8) {
                PetView(look: preview(item), mood: .happy, size: 92)
                Text(item.title).font(.headline)
                (item.isWorn ? Text("Porté") : item.isOwned ? Text("Mettre") : coinText(item.price, color: Color(red: 1, green: 0.88, blue: 0.45)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(item.isWorn ? ink : .white)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(item.isWorn ? ink.opacity(0.12) : pink, in: Capsule())
            }
            .padding(14)
            .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .disabled(item.isWorn)
    }

    /// Chaque case montre l'animal actuel avec l'article dessus.
    private func preview(_ item: ShopItem) -> PetLook {
        var result = look
        switch item {
        case .species(let value): result.species = value
        case .accessory(let value): result.accessory = value
        case .tint(let value):
            result.skin = value.colors?.skin
            result.accent = value.colors?.accent
        }
        return result
    }

    private func tap(_ item: ShopItem) {
        if item.isOwned {
            item.wear()
            refresh()
        } else if coins >= item.price {
            wanted = item
        } else {
            missing = item.price - coins
        }
    }

    private func refresh() {
        withAnimation(.spring) { look = PetStore.look }
        Task { await PetStore.push(PetStore.state()) }
    }
}
