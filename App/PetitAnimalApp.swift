import ActivityKit
import SwiftUI

@main
struct PetitAnimalApp: App {
    #if DEBUG
    init() {
        if UserDefaults.standard.bool(forKey: "starve") { PetStore.starve() }
        if UserDefaults.standard.bool(forKey: "photo") { CustomPet.shared.useSample() }
    }
    #endif

    @ObservedObject private var custom = CustomPet.shared

    var body: some Scene {
        WindowGroup {
            Group {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "gallery") { Gallery() } else { ContentView() }
            #else
            ContentView()
            #endif
            }
            .environment(\.petPhoto, custom.image)
        }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("wantsLive") private var wantsLive = true
    @AppStorage("coins") private var coins = 0
    @AppStorage("deadSpecies") private var dead = ""
    @AppStorage("rulesSeen") private var rulesSeen = false
    @State private var config = RemoteConfig.saved
    @State private var state = PetStore.state()
    @State private var name = PetStore.name
    @State private var floating = false
    @State private var busy = false
    @State private var problem: String?
    @State private var gift = 0
    @State private var playing = ContentView.firstScreen
    @State private var shopping = ContentView.firstShop
    @AppStorage("food") private var food = 3

    private let tick = Timer.publish(every: 30, on: .main, in: .common).autoconnect()
    private let pink = Color(red: 0.93, green: 0.33, blue: 0.49)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: config.waterTop) ?? Color(red: 0.80, green: 0.94, blue: 0.98),
                    Color(hex: config.waterBottom) ?? Color(red: 0.45, green: 0.76, blue: 0.88)
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                TextField("Son nom", text: $name)
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .multilineTextAlignment(.center)
                    .submitLabel(.done)
                    .onSubmit(rename)
                Text(state.text).font(.title3)

                Spacer()
                PetView(look: state.look, mood: state.mood(), size: 240)
                    .offset(y: floating ? -10 : 10)
                    .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: floating)
                    .onTapGesture { act(.play) }
                    .accessibilityAction(named: "Câlin") { act(.play) }
                Text(hint)
                    .font(state.fullness <= 0 ? .headline : .footnote)
                    .foregroundStyle(state.fullness <= 0 ? Color(red: 0.62, green: 0.07, blue: 0.10) : Color(red: 0.10, green: 0.22, blue: 0.32))
                Spacer()

                Button { shopping = true } label: {
                    HStack {
                        Label("Boutique", systemImage: "bag.fill")
                        Spacer()
                        coinText(coins).monospacedDigit()
                    }
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .frame(height: 48)
                    .background(.white.opacity(0.6), in: Capsule())
                }

                level("Ventre", state.fullness)
                level("Moral", state.joy)

                HStack(spacing: 12) {
                    Button { act(.eat) } label: {
                        Text("Nourrir \(state.look.species.food) \(food)").frame(maxWidth: .infinity)
                    }
                    .disabled(food == 0 || state.fullness >= PetStore.isFull)
                    Button { playing = true } label: {
                        Label("Mini-jeux", systemImage: "gamecontroller.fill").frame(maxWidth: .infinity)
                    }
                }
                .font(.headline)
                .foregroundStyle(.white)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(pink)
                .disabled(busy)

                Toggle("Dans la Dynamic Island", isOn: $wantsLive).tint(pink)
                if let problem {
                    Text(problem).font(.footnote).multilineTextAlignment(.center)
                }
            }
            .padding(24)
            .foregroundStyle(Color(red: 0.10, green: 0.22, blue: 0.32))

            if let species = Species(rawValue: dead) {
                GoodbyeView(species: species, name: name) { dead = "" } shop: {
                    dead = ""
                    shopping = true
                }
            }
        }
        .alert("Il compte sur toi", isPresented: .init(get: { !rulesSeen && dead.isEmpty }, set: { if !$0 { rulesSeen = true } })) {
            Button("Compris") {
                rulesSeen = true
                Task { await Reminders.ask() }
            }
        } message: {
            Text("Gagne sa nourriture dans les mini-jeux. S'il reste \(Int(min(720, max(24, config.deathHours ?? 72)))) heures le ventre vide, il meurt, et un animal acheté est à racheter, à moitié prix. Autorise les notifications pour être prévenu à temps.")
        }
        .environment(\.colorScheme, .light)
        .onAppear { floating = true }
        .onOpenURL { url in if url.host() == "jeux" { shopping = false; playing = true } }
        .fullScreenCover(isPresented: $shopping) {
            ShopView {
                shopping = false
                Task { await sync() }
            }
        }
        .fullScreenCover(isPresented: $playing) {
            GamesView(look: state.look, game: ContentView.firstGame) {
                playing = false
                state = PetStore.state()
            }
        }
        .onReceive(tick) { _ in if !busy { PetStore.checkDeath(); state = PetStore.state() } }
        .onChange(of: phase, initial: true) { _, new in
            guard new == .active else { return }
            Task {
                PetStore.checkDeath()
                let given = PetStore.claimDaily()
                if given > 0 { gift = given }
                await sync()
                await RemoteConfig.refresh()
                config = RemoteConfig.saved
                await sync()
                Reminders.schedule()
            }
        }
        .onChange(of: wantsLive) { _, _ in Task { await sync() } }
    }

    // Les captures de GitHub ouvrent un jeu directement. Jamais dans la version finale.
    #if DEBUG
    private static var firstGame: GameKind? { GameKind(rawValue: UserDefaults.standard.string(forKey: "game") ?? "") }
    private static var firstScreen: Bool { UserDefaults.standard.string(forKey: "game") != nil }
    private static var firstShop: Bool { UserDefaults.standard.bool(forKey: "shop") }
    #else
    private static var firstShop: Bool { false }
    private static var firstGame: GameKind? { nil }
    private static var firstScreen: Bool { false }
    #endif

    private func level(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold)).frame(width: 64, alignment: .leading)
            ProgressView(value: value).tint(pink)
        }
    }

    private var hint: String {
        if state.fullness <= 0 {
            let hours = max(1, Int((PetStore.deathDate().timeIntervalSinceNow / 3600).rounded(.up)))
            return "Ventre vide : il meurt dans \(hours) h"
        }
        return gift > 0 ? "Cadeau du jour : +\(gift) \(state.look.species.food)" : "Touche-le pour un câlin"
    }

    private func act(_ action: PetAction) {
        guard !busy else { return }
        busy = true
        Task {
            withAnimation(.spring) { state = PetStore.state(action: action) }
            await PetStore.act(action)
            withAnimation(.spring) { state = PetStore.state() }
            busy = false
        }
    }

    private func rename() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        name = clean.isEmpty ? "Axo" : String(clean.prefix(14))
        PetStore.name = name
        Task { await sync(restart: true) }
    }

    /// Met l'île à jour, et la relance si elle a disparu ou date de plus d'une heure.
    private func sync(restart: Bool = false) async {
        state = PetStore.state()
        problem = nil
        guard wantsLive else { await PetStore.stop(); return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            problem = "Active « Activités en direct » pour Axo dans Réglages."
            return
        }
        if restart || !PetStore.isLive || PetStore.liveIsOld || PetStore.photoChanged {
            do { try await PetStore.start() } catch {
                problem = "Impossible de lancer l'île : \(error.localizedDescription)"
            }
        } else {
            await PetStore.push(state)
        }
    }
}

#if DEBUG
/// Tous les animaux, humeurs et accessoires sur un écran, pour les captures de GitHub.
struct Gallery: View {
    var body: some View {
        VStack(spacing: 10) {
            ForEach(Species.allCases, id: \.self) { species in
                HStack(spacing: 2) {
                    ForEach(Accessory.allCases.prefix(5), id: \.self) { PetView(look: PetLook(species: species, accessory: $0), mood: .happy, size: 74) }
                }
                HStack(spacing: 2) {
                    ForEach(Accessory.allCases.suffix(4), id: \.self) {
                        PetView(look: PetLook(species: species, accessory: $0, skin: "#BD94FF", accent: "#5B3FD6", legend: $0 == .casque), mood: $0 == .couronne ? .hungry : .happy, size: 86)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.35, green: 0.55, blue: 0.68))
    }
}
#endif
