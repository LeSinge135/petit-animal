import Foundation
import UserNotifications

/// Les rappels locaux. Sans eux, l'animal pourrait mourir sans que personne soit prévenu.
@MainActor
enum Reminders {
    private static let ids = ["faim", "danger24", "danger12"]

    static func ask() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        schedule()
    }

    static func schedule(now: Date = Date()) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        let name = PetStore.name, death = PetStore.deathDate(now: now)
        add(ids[0], at: daytime(PetStore.hungryDate(now: now)), now, "\(name) a faim", "Une petite partie pour lui gagner à manger ?")
        add(ids[1], at: death.addingTimeInterval(-24 * 3600), now, "\(name) est très faible", "Sans nourriture, il meurt dans 24 heures.")
        add(ids[2], at: death.addingTimeInterval(-12 * 3600), now, "\(name) va mourir de faim", "Il lui reste 12 heures. Une portion suffit à le sauver.")
    }

    /// Un simple petit creux ne réveille personne : on attend le matin.
    private static func daytime(_ date: Date) -> Date {
        let calendar = Calendar.current, config = RemoteConfig.saved
        guard config.isNight(calendar.component(.hour, from: date)) else { return date }
        let hour = min(23, max(0, config.sleepTo ?? 7))
        return calendar.nextDate(after: date, matching: DateComponents(hour: hour, minute: 30), matchingPolicy: .nextTime) ?? date
    }

    private static func add(_ id: String, at date: Date, _ now: Date, _ title: String, _ body: String) {
        let delay = date.timeIntervalSince(now)
        guard delay > 60 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
