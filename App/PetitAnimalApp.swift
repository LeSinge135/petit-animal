import ActivityKit
import SwiftUI

@main
struct PetitAnimalApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "gallery") { Gallery() } else { ContentView() }
            #else
            ContentView()
            #endif
        }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("wantsLive") private var wantsLive = true
    @AppStorage("species") private var species = Species.axolotl
    @AppStorage("accessory") private var accessory = Accessory.aucun
    @State private var config = RemoteConfig.saved
    @State private var state = PetStore.state()
    @State private var name = PetStore.name
    @State private var floating = false
    @State private var busy = false
    @State private var problem: String?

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
                Spacer()

                HStack {
                    Picker("Animal", selection: $species) {
                        ForEach(Species.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Spacer()
                    Picker("Accessoire", selection: $accessory) {
                        ForEach(Accessory.allCases, id: \.self) { Text($0 == .aucun ? "Accessoire" : $0.title).tag($0) }
                    }
                }
                .pickerStyle(.menu)
                .tint(Color(red: 0.10, green: 0.22, blue: 0.32))

                level("Ventre", state.fullness)
                level("Moral", state.joy)

                HStack(spacing: 12) {
                    Button { act(.eat) } label: {
                        Label("Nourrir", systemImage: "fish.fill").frame(maxWidth: .infinity)
                    }
                    Button { act(.play) } label: {
                        Label("Jouer", systemImage: "sparkles").frame(maxWidth: .infinity)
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
        }
        .environment(\.colorScheme, .light)
        .onAppear { floating = true }
        .onReceive(tick) { _ in if !busy { state = PetStore.state() } }
        .onChange(of: phase, initial: true) { _, new in
            guard new == .active else { return }
            Task {
                await sync()
                await RemoteConfig.refresh()
                config = RemoteConfig.saved
                await sync()
            }
        }
        .onChange(of: species) { _, _ in Task { await sync() } }
        .onChange(of: accessory) { _, _ in Task { await sync() } }
        .onChange(of: wantsLive) { _, _ in Task { await sync() } }
    }

    private func level(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold)).frame(width: 64, alignment: .leading)
            ProgressView(value: value).tint(pink)
        }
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
        if restart || !PetStore.isLive || PetStore.liveIsOld {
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
        VStack(spacing: 14) {
            ForEach(Species.allCases, id: \.self) { species in
                HStack(spacing: 4) {
                    ForEach(Accessory.allCases, id: \.self) {
                        PetView(look: PetLook(species: species, accessory: $0), mood: .happy, size: 70)
                    }
                }
                HStack(spacing: 4) {
                    ForEach([PetMood.hungry, .asleep, .eating, .playing], id: \.self) {
                        PetView(look: PetLook(species: species), mood: $0, size: 70)
                    }
                    PetView(look: PetLook(species: species, accessory: .chapeau), mood: .happy, size: 28)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.35, green: 0.55, blue: 0.68))
    }
}
#endif
