import SwiftUI

struct ShopView: View {
    var close: () -> Void

    @AppStorage("coins") private var coins = 0
    @State private var look = PetStore.look
    @State private var wanted: ShopItem?
    @State private var missing: Int?
    @State private var prize: Chest.Prize?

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
                    if Chest.price > 0 { chest }
                    section("Animaux", ShopItem.animals)
                    section("Accessoires", ShopItem.accessories)
                    section("Skins", ShopItem.tints)
                    if let soon = RemoteConfig.saved.soon, !soon.isEmpty { soonTile(String(soon.prefix(16))) }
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
        .overlay { if let prize { reveal(prize) } }
        #if DEBUG
        .onAppear { if UserDefaults.standard.bool(forKey: "chest") { prize = .item(.tint(.galaxie), .legendaire) } }
        #endif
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

    // MARK: Coffre

    private var odds: String {
        Rarity.allCases.map { "\($0.rawValue) \($0.chance) %" }.joined(separator: " · ")
    }

    private var chest: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Text("🎁").font(.system(size: 48))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Coffre surprise").font(.title3.bold())
                    Text("Un accessoire ou un skin que tu n'as pas encore.").font(.subheadline)
                }
            }
            Text(odds + ". Catégorie déjà complète : \(Chest.refund) pièces rendues.").font(.footnote)
            Button {
                if coins < Chest.price { missing = Chest.price - coins } else {
                    withAnimation(.spring) { prize = Chest.open() }
                }
            } label: {
                (Text("Ouvrir  ") + coinText(Chest.price, color: Color(red: 1, green: 0.88, blue: 0.45)))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(pink, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 20))
    }

    private func reveal(_ prize: Chest.Prize) -> some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                switch prize {
                case .item(let item, let rarity):
                    Text(rarity.rawValue).font(.headline).foregroundStyle(pink)
                    PetView(look: preview(item), mood: .playing, size: 170)
                    Text(item.title).font(.system(.title, design: .rounded).bold())
                    Button {
                        item.wear()
                        self.prize = nil
                        refresh()
                    } label: { Text("Mettre").foregroundStyle(.white).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                    Button { self.prize = nil } label: { Text("Garder pour plus tard").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                case .coins(let count, let rarity):
                    Text("\(rarity.rawValue) : tu as déjà tout").font(.headline)
                    Text("\(count) pièces rendues").font(.system(.title, design: .rounded).bold())
                    Button { self.prize = nil } label: { Text("OK").foregroundStyle(.white).frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent)
                }
            }
            .font(.headline)
            .controlSize(.large)
            .tint(pink)
            .padding(24)
            .background(.white, in: RoundedRectangle(cornerRadius: 28))
            .padding(28)
        }
        .accessibilityAddTraits(.isModal)
    }

    private func soonTile(_ title: String) -> some View {
        HStack(spacing: 16) {
            PetView(look: look, mood: .happy, size: 76).colorMultiply(.black).opacity(0.75)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title2.bold())
                Text("Un nouveau skin arrive.").font(.subheadline)
            }
            Spacer()
            Image(systemName: "lock.fill")
        }
        .padding(16)
        .background(.white.opacity(0.5), in: RoundedRectangle(cornerRadius: 20))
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
                if item.rarity == .legendaire {
                    Text("Légendaire").font(.caption.bold()).foregroundStyle(Color(red: 0.36, green: 0.25, blue: 0.84))
                }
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
            result.legend = value == .galaxie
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
