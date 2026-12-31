import ActivityKit
import SwiftUI

@main
struct PetitAnimalApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("wantsLive") private var wantsLive = true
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
                colors: [Color(red: 0.80, green: 0.94, blue: 0.98), Color(red: 0.45, green: 0.76, blue: 0.88)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                TextField("Son nom", text: $name)
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .multilineTextAlignment(.center)
                    .submitLabel(.done)
                    .onSubmit(rename)
                Text(state.mood().text).font(.title3)

                Spacer()
                AxolotlView(mood: state.mood(), size: 260)
                    .offset(y: floating ? -10 : 10)
                    .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: floating)
                    .onTapGesture { act(.play) }
                Spacer()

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
            if new == .active { Task { await sync() } }
        }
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
