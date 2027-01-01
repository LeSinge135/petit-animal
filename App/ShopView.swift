import SwiftUI

struct ShopView: View {
    var close: () -> Void

    @AppStorage("coins") private var coins = 0
    @State private var look = PetStore.look
    @State private var wanted: ShopItem?
    @State private var missing: Int?
    @State private var prize: Chest.Prize?
    @State private var tab = Tab.shop
    @State private var traded: ShopItem?
    @State private var opening = false
    @State private var creating = false
    @AppStorage("shards") private var shards = 0

    private enum Tab { case shop, collection }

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

            Picker("Rayon", selection: $tab) {
                Text("Boutique").tag(Tab.shop)
                Text("Collection").tag(Tab.collection)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)

            ScrollView {
                if tab == .collection { collection } else {
                VStack(alignment: .leading, spacing: 12) {
                    if Chest.price > 0 { chest }
                    section("Animaux", ShopItem.animals)
                    section("Accessoires", ShopItem.accessories.filter { !$0.isExclusive })
                    section("Skins", ShopItem.tints.filter { !$0.isExclusive })
                    if let soon = RemoteConfig.saved.soon, !soon.isEmpty { soonTile(String(soon.prefix(16))) }
                }
                .padding(20)
                }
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
        .onAppear { if UserDefaults.standard.bool(forKey: "chest") { prize = .item(.tint(.galaxie), .legendaire) }
            if UserDefaults.standard.bool(forKey: "create") { creating = true }
            if UserDefaults.standard.bool(forKey: "shaking") { prize = .item(.tint(.galaxie), .legendaire); opening = true }
            if UserDefaults.standard.bool(forKey: "collection") { tab = .collection } }
        #endif
        .environment(\.colorScheme, .light)
        .sheet(isPresented: $creating) {
            CustomPetView {
                creating = false
                refresh()
            }
        }
        .alert(wanted.map { "Acheter « \($0.title) » ?" } ?? "", isPresented: .init(get: { wanted != nil }, set: { if !$0 { wanted = nil } }), presenting: wanted) { item in
            Button("Acheter pour \(item.price) pièces") {
                if item.buy() { refresh() }
            }
            Button("Annuler", role: .cancel) {}
        } message: { item in
            Text("Il te restera \(max(0, coins - item.price)) pièces." + (ShopItem.animals.contains(item) ? " S'il meurt de faim, il faudra le racheter, à moitié prix." : ""))
        }
        .alert("Échanger tes éclats ?", isPresented: .init(get: { traded != nil }, set: { if !$0 { traded = nil } }), presenting: traded) { item in
            Button("Échanger \(item.shardCost ?? 0) 💎") {
                if let rarity = item.rarity, Chest.trade(item) { withAnimation(.spring) { prize = .item(item, rarity) } }
            }
            Button("Annuler", role: .cancel) {}
        } message: { item in
            Text("Tu reçois cet objet mystère : \(item.rarity?.rawValue ?? "").")
        }
        .alert("Pas assez de pièces", isPresented: .init(get: { missing != nil }, set: { if !$0 { missing = nil } }), presenting: missing) { _ in
            Button("OK", role: .cancel) {}
        } message: { count in
            Text("Il t'en manque \(count). Tu en gagnes dans les mini-jeux.")
        }
    }

    // MARK: Collection

    private func tone(_ rarity: Rarity) -> Color {
        switch rarity {
        case .basique: return Color(red: 0.33, green: 0.41, blue: 0.50)
        case .rare: return Color(red: 0.10, green: 0.40, blue: 0.80)
        case .epique: return Color(red: 0.52, green: 0.22, blue: 0.78)
        case .legendaire: return Color(red: 0.70, green: 0.40, blue: 0.0)
        }
    }

    private var collection: some View {
        let all = ShopItem.collection
        let found = all.filter(\.isOwned).count
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(found) sur \(all.count) débloqués").font(.headline)
            ProgressView(value: Double(found), total: Double(all.count)).tint(pink)
            Text("Tu as \(shards) 💎. Chaque caisse en donne 1. Échange-les contre un objet introuvable en boutique.")
                .font(.subheadline)
            ForEach(Rarity.allCases, id: \.self) { rarity in
                Text(rarity.rawValue).font(.title3.bold()).foregroundStyle(tone(rarity))
                    .padding(.top, 8).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(all.filter { $0.rarity == rarity }) { piece($0, rarity) }
                }
            }
        }
        .padding(20)
    }

    /// Noir tant que l'objet n'est pas débloqué. Une fois débloqué, on le met d'un toucher.
    private func piece(_ item: ShopItem, _ rarity: Rarity) -> some View {
        let owned = item.isOwned
        let canTrade = !owned && shards >= (item.shardCost ?? .max)
        return Button {
            if owned {
                item.wear()
                refresh()
            } else {
                traded = item
            }
        } label: {
            VStack(spacing: 6) {
                PetView(look: preview(item), mood: .happy, size: 70)
                    .colorMultiply(owned ? .white : .black)
                    .overlay { if !owned { Text("?").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(.white) } }
                Text(owned ? item.title : "???").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(item.isWorn ? "Porté" : owned ? "Mettre" : item.shardCost.map { "\(min(shards, $0))/\($0) 💎" } ?? "Boutique").font(.caption.weight(canTrade ? .bold : .regular))
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(owned ? 0.85 : 0.45), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(tone(rarity), lineWidth: owned ? 2 : 0))
        }
        .buttonStyle(.plain)
        .allowsHitTesting(canTrade || (owned && !item.isWorn))
        .accessibilityLabel(owned ? item.title : "Objet à débloquer, \(rarity.rawValue)")
    }

    // MARK: Caisse

    private var odds: String {
        Rarity.allCases.map { "\($0.rawValue) \($0.chance) %" }.joined(separator: " · ")
    }

    private var chest: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Text("🎁").font(.system(size: 48))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Caisse surprise").font(.title3.bold())
                    Text("Un objet que tu n'as pas encore, parfois introuvable en boutique.").font(.subheadline)
                }
            }
            Text(odds + ". Catégorie déjà complète : \(Chest.refund) pièces rendues.").font(.footnote)
            Text("Chaque caisse donne aussi 1 éclat 💎, à échanger dans la collection.").font(.footnote)
            Button {
                if coins < Chest.price { missing = Chest.price - coins } else {
                    openCrate()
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
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { if opening { show() } }
            if opening { CrateShake(color: tone(rarity(of: prize))).onTapGesture { show() } } else {
            VStack(spacing: 14) {
                switch prize {
                case .item(let item, let rarity):
                    Text(rarity.rawValue).font(.headline).foregroundStyle(tone(rarity))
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
            .transition(.scale(scale: 0.6).combined(with: .opacity))
            if [.epique, .legendaire].contains(rarity(of: prize)) { Confetti() }
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    private func rarity(of prize: Chest.Prize) -> Rarity {
        switch prize {
        case .item(_, let rarity), .coins(_, let rarity): return rarity
        }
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
                if item.isHalfPrice {
                    (Text("-50 %  ").bold() + Text("\(item.fullPrice)").strikethrough())
                        .font(.subheadline)
                        .accessibilityLabel("Moitié prix, au lieu de \(item.fullPrice) pièces")
                }
                (item.isWorn ? Text(item == .species(.perso) ? "Changer l'image" : "Porté") : item.isOwned ? Text("Mettre") : coinText(item.price, color: Color(red: 1, green: 0.88, blue: 0.45)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(item.isWorn ? ink : .white)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(item.isWorn ? ink.opacity(0.12) : pink, in: Capsule())
            }
            .padding(14)
            .background(.white.opacity(0.75), in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .disabled(item.isWorn && item != .species(.perso))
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

    private func openCrate() {
        guard prize == nil, let won = Chest.open() else { return }
        prize = won
        opening = true
        Task {
            for _ in 0..<7 {
                Effects.shake()
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
            guard opening else { return }
            show()
        }
    }

    private func show() {
        withAnimation(.spring(duration: 0.4, bounce: 0.4)) { opening = false }
        Effects.win()
    }

    private func tap(_ item: ShopItem) {
        if item == .species(.perso) {
            creating = true
        } else if item.isOwned {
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
