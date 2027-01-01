import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct PetitAnimalWidgetBundle: WidgetBundle {
    var body: some Widget {
        PetLiveActivity()
    }
}

private let pink = Color(red: 1.0, green: 0.55, blue: 0.68)

struct PetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PetAttributes.self) { context in
            // Écran verrouillé
            let mood = context.state.mood(stale: context.isStale)
            HStack(spacing: 14) {
                PetView(look: context.state.look, mood: mood, size: 76)
                    .environment(\.petPhoto, context.attributes.photo.flatMap(UIImage.init))
                VStack(alignment: .leading, spacing: 8) {
                    Text(context.attributes.name).font(.headline).lineLimit(1)
                    Text(context.state.says(stale: context.isStale)).font(.subheadline).foregroundStyle(.secondary)
                    PetButtons(state: context.state)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .activityBackgroundTint(Color(red: 0.05, green: 0.16, blue: 0.25))
            .activitySystemActionForegroundColor(.white)
            .environment(\.colorScheme, .dark)
        } dynamicIsland: { context in
            let mood = context.state.mood(stale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PetView(look: context.state.look, mood: mood, size: 68)
                    .environment(\.petPhoto, context.attributes.photo.flatMap(UIImage.init))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 6) {
                        PetLevel(symbol: "fork.knife", value: context.isStale ? 0.2 : context.state.fullness)
                        PetLevel(symbol: "heart.fill", value: context.state.joy)
                    }
                    .padding(.top, 8)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.attributes.name).font(.headline).lineLimit(1)
                        Text(context.state.says(stale: context.isStale)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    PetButtons(state: context.state)
                }
            } compactLeading: {
                PetView(look: context.state.look, mood: mood, size: 28)
                    .environment(\.petPhoto, context.attributes.photo.flatMap(UIImage.init))
            } compactTrailing: {
                Image(systemName: mood.symbol).foregroundStyle(pink)
            } minimal: {
                PetView(look: context.state.look, mood: mood, size: 24)
                    .environment(\.petPhoto, context.attributes.photo.flatMap(UIImage.init))
            }
            .keylineTint(pink)
        }
    }
}

struct PetLevel: View {
    var symbol: String
    var value: Double

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.caption2).foregroundStyle(pink)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.2))
                Capsule().fill(pink).frame(width: max(6, 44 * value))
            }
            .frame(width: 44, height: 6)
        }
    }
}

struct PetButtons: View {
    var state: PetAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            if state.food > 0 {
                Button(intent: FeedPetIntent()) {
                    Text("Nourrir \(state.look.species.food) \(state.food)").frame(maxWidth: .infinity)
                }
                .tint(pink)
            } else if let url = URL(string: "petitanimal://jeux") {
                // Plus rien à manger : on ouvre les mini-jeux dans l'appli.
                Link(destination: url) {
                    Text("Gagner \(state.look.species.food)")
                        .foregroundStyle(pink)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(pink.opacity(0.25), in: Capsule())
                }
            }
            Button(intent: PlayPetIntent()) {
                Label("Câlin", systemImage: "heart.fill").frame(maxWidth: .infinity)
            }
            .tint(pink)
        }
        .font(.subheadline.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .buttonStyle(.bordered)
    }
}
