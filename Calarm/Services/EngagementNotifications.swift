//
//  EngagementNotifications.swift
//  Calarm
//
//  Avisos para quien deja de abrir la app: «Mañana: Reunión con Ana» la víspera
//  de un evento, y de vez en cuando una idea para sacarle más partido a
//  Calarmi. Son notificaciones locales que se programan por adelantado; cada
//  vez que la app se abre o se va a segundo plano se borran y se vuelven a
//  programar a partir de ese momento. Por eso solo llegan si la persona lleva
//  un tiempo sin abrirla, y nunca mientras la usa a diario.
//

import Foundation
import SwiftData
import UIKit
import UserNotifications

/// A dónde lleva el toque en un aviso.
nonisolated enum EngagementRoute: String, Sendable {
    case alarms, newAlarm, calendar, countdowns, assistant, settings
}

/// Un aviso ya decidido: qué dice y cuándo sale.
nonisolated struct PlannedNudge: Equatable, Sendable {
    enum Kind: String, Sendable {
        case event, tip
    }

    let id: String
    let kind: Kind
    let fireDate: Date
    let title: String
    let body: String
    let route: EngagementRoute
    var reminderID: UUID? = nil
    var countdownID: UUID? = nil
}

/// Decide qué avisos programar y cuándo. Sin sistema de por medio, para poder
/// probarlo: recibe los eventos y las ideas ya escritos.
nonisolated enum EngagementPlanner {
    /// Algo que pasa en una fecha: un evento del calendario, una alarma propia
    /// de un cumpleaños o un aniversario, una cuenta regresiva que llega a cero.
    struct Event: Equatable, Sendable {
        let id: String
        let start: Date
        /// Ya escrito para salir la víspera («Mañana: …»).
        let title: String
        let body: String
        let route: EngagementRoute
        var reminderID: UUID? = nil
        var countdownID: UUID? = nil
    }

    /// Una idea para usar la app.
    struct Tip: Equatable, Sendable {
        let id: String
        let title: String
        let body: String
        let route: EngagementRoute
    }

    /// Los avisos de un evento salen la víspera a esta hora…
    static let eventHour = 20
    /// …y las ideas, a esta otra.
    static let tipHour = 19
    /// Lo mínimo sin abrir la app antes del primer aviso.
    static let quietPeriod: TimeInterval = 20 * 60 * 60
    /// Días sin abrir la app tras los que llega una idea.
    static let tipDays = [3, 7, 14]
    /// Hasta dónde se mira hacia delante.
    static let horizon: TimeInterval = 15 * 24 * 60 * 60
    static let maxEventNudges = 3
    static let maxNudges = 5

    /// Como mucho un aviso por día y `maxNudges` en total. Un evento gana a una
    /// idea el mismo día.
    static func plan(
        now: Date,
        lastActive: Date,
        events: [Event],
        tips: [Tip],
        calendar: Calendar = .current
    ) -> [PlannedNudge] {
        let earliest = max(now, lastActive.addingTimeInterval(quietPeriod))
        let latest = now.addingTimeInterval(horizon)
        var takenDays = Set<Date>()
        var nudges: [PlannedNudge] = []

        for event in events.sorted(by: { $0.start < $1.start }) {
            guard nudges.count < maxEventNudges else { break }
            guard let eve = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: event.start)),
                  let fire = calendar.date(bySettingHour: eventHour, minute: 0, second: 0, of: eve),
                  fire >= earliest, fire <= latest, fire < event.start else { continue }
            let day = calendar.startOfDay(for: fire)
            guard takenDays.insert(day).inserted else { continue }
            nudges.append(PlannedNudge(
                id: "event.\(event.id)",
                kind: .event,
                fireDate: fire,
                title: event.title,
                body: event.body,
                route: event.route,
                reminderID: event.reminderID,
                countdownID: event.countdownID
            ))
        }

        var remainingTips = tips[...]
        let lastActiveDay = calendar.startOfDay(for: lastActive)
        for days in tipDays {
            guard let tip = remainingTips.first else { break }
            guard let day = calendar.date(byAdding: .day, value: days, to: lastActiveDay),
                  let fire = calendar.date(bySettingHour: tipHour, minute: 0, second: 0, of: day),
                  fire >= earliest, fire <= latest else { continue }
            guard takenDays.insert(calendar.startOfDay(for: fire)).inserted else { continue }
            remainingTips = remainingTips.dropFirst()
            nudges.append(PlannedNudge(
                id: "tip.\(tip.id)",
                kind: .tip,
                fireDate: fire,
                title: tip.title,
                body: tip.body,
                route: tip.route
            ))
        }

        return Array(nudges.sorted { $0.fireDate < $1.fireDate }.prefix(maxNudges))
    }

    /// Las ideas en el orden en que conviene mostrarlas, sin repetir las que ya
    /// salieron mientras queden otras.
    static func pendingTips(_ tips: [Tip], shown: Set<String>) -> [Tip] {
        let fresh = tips.filter { !shown.contains($0.id) }
        return fresh.isEmpty ? tips : fresh
    }
}

/// Programa los avisos en el sistema y atiende sus toques.
@MainActor
enum EngagementNotifications {
    static let identifierPrefix = "calarm.engagement."
    private static let threadID = "calarm.engagement"

    private enum Key {
        static let lastActive = "engagement.lastActiveAt"
        static let planned = "engagement.planned"
        static let shownTips = "engagement.shownTips"
    }

    private static var defaults: UserDefaults { .standard }

    /// La última vez que la persona tuvo la app delante.
    static var lastActive: Date? {
        defaults.object(forKey: Key.lastActive) as? Date
    }

    static func markActive(_ date: Date = .now) {
        defaults.set(date, forKey: Key.lastActive)
    }

    /// Pide permiso para notificar, una sola vez y con la app en pantalla.
    static func requestAuthorizationIfNeeded() async {
        guard UIApplication.shared.applicationState == .active else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    /// Quita los avisos que estén esperando (al apagar el ajuste).
    static func cancelAll() {
        let ids = plannedIDs()
        if !ids.isEmpty {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
        defaults.removeObject(forKey: Key.planned)
    }

    /// Borra lo programado y vuelve a programar desde `lastActive`.
    /// `meetings`: los eventos del calendario que ya leyó la app (`nil` si el
    /// calendario está apagado).
    static func reschedule(
        settings: AppSettings,
        container: ModelContainer,
        meetings: [Meeting]?,
        preferences: MeetingPreferencesStore,
        now: Date = .now
    ) async {
        rememberShownTips(now: now)
        cancelAll()
        guard settings.engagementNotificationsEnabled, settings.onboardingCompleted else { return }

        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }

        let context = container.mainContext
        let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
        let countdowns = (try? context.fetch(FetchDescriptor<CountdownEvent>())) ?? []

        let events = upcomingEvents(
            settings: settings, meetings: meetings ?? [], preferences: preferences,
            reminders: reminders, countdowns: countdowns, now: now
        )
        let tips = EngagementPlanner.pendingTips(
            tipCatalog(settings: settings, reminders: reminders, countdowns: countdowns),
            shown: shownTips()
        )
        let plan = EngagementPlanner.plan(
            now: now, lastActive: lastActive ?? now, events: events, tips: tips
        )

        var scheduled: [String: Date] = [:]
        for nudge in plan {
            let request = makeRequest(for: nudge)
            do {
                try await center.add(request)
                scheduled[request.identifier] = nudge.fireDate
            } catch {
                ShareDiagnostics.log("❌ aviso «\(nudge.id)»: \(error.localizedDescription)")
            }
        }
        defaults.set(scheduled.mapValues(\.timeIntervalSince1970), forKey: Key.planned)
    }

    // MARK: - Toques

    /// Lo que pasa al tocar una notificación de Calarmi (también las de un
    /// cambio en una alarma compartida, que traen su `reminderID`).
    static func open(route: String?, reminderID: UUID?, countdownID: UUID?) {
        if let reminderID {
            OpenReminderRequest.post(reminderID)
            return
        }
        if let countdownID {
            CountdownOpenRequest.post(countdownID)
            TabRequest.post(.countdowns)
            return
        }
        guard let route = route.flatMap(EngagementRoute.init(rawValue:)) else { return }
        switch route {
        case .alarms: TabRequest.post(.alarms)
        case .newAlarm:
            TabRequest.post(.alarms)
            NewAlarmRequest.post()
        case .calendar: TabRequest.post(.calendar)
        case .countdowns:
            TabRequest.post(.countdowns)
            CountdownOpenRequest.post(nil)
        case .assistant: TabRequest.post(.assistant)
        case .settings: TabRequest.post(.settings)
        }
    }

    // MARK: - Qué decir

    private static func upcomingEvents(
        settings: AppSettings,
        meetings: [Meeting],
        preferences: MeetingPreferencesStore,
        reminders: [Reminder],
        countdowns: [CountdownEvent],
        now: Date
    ) -> [EngagementPlanner.Event] {
        let horizonEnd = now.addingTimeInterval(EngagementPlanner.horizon)
        let time = DateFormatter()
        time.locale = LocalizationManager.shared.currentLocale
        time.dateStyle = .none
        time.timeStyle = .short
        var events: [EngagementPlanner.Event] = []

        // Del calendario, solo los que tienen alarma: si la persona se la quitó
        // a un evento, no se le insiste.
        if settings.teamsDetectionEnabled, settings.alarmsEnabled {
            for meeting in meetings where meeting.startDate > now && meeting.startDate < horizonEnd {
                guard !preferences.activeLeadTimes(for: meeting).isEmpty else { continue }
                let title = meeting.title.isEmpty ? appLocalized("Evento") : meeting.title
                let at = time.string(from: meeting.startDate)
                events.append(.init(
                    id: "calendar.\(meeting.id)",
                    start: meeting.startDate,
                    title: appLocalized("Mañana: \(title)"),
                    body: appLocalized("A las \(at). Tu alarma ya está lista."),
                    route: .calendar
                ))
            }
        }

        // Cumpleaños, aniversarios y eventos propios, salvo los que ya avisan
        // con medio día o más de anticipación.
        let dated: Set<ReminderCategory> = [.birthday, .anniversary, .event]
        for reminder in reminders where reminder.isEnabled && dated.contains(reminder.category) {
            guard !reminder.leadTimes.contains(where: { $0.seconds >= 12 * 60 * 60 }),
                  let next = AlarmEntity.nextRing(of: reminder, after: now),
                  next < horizonEnd else { continue }
            let title = reminder.title.isEmpty ? reminder.category.localizedTitle : reminder.title
            // Suena antes del evento si tiene anticipación: se dice esa hora.
            let ring = next.addingTimeInterval(-(reminder.leadTimes.map(\.seconds).max() ?? 0))
            let at = time.string(from: ring)
            events.append(.init(
                id: "reminder.\(reminder.id.uuidString)",
                start: next,
                title: appLocalized("Mañana: \(title)"),
                body: appLocalized("Tu alarma suena a las \(at)."),
                route: .alarms,
                reminderID: reminder.id
            ))
        }

        for countdown in countdowns {
            let target = CountdownMath.target(
                date: countdown.date,
                includesTime: countdown.includesTime,
                repeatsYearly: countdown.repeatsYearly,
                now: now
            )
            guard target > now, target < horizonEnd else { continue }
            let title = countdown.title.isEmpty ? appLocalized("Cuenta regresiva") : countdown.title
            events.append(.init(
                id: "countdown.\(countdown.id.uuidString)",
                start: target,
                title: appLocalized("Mañana: \(title)"),
                body: appLocalized("Tu cuenta regresiva llega a cero."),
                route: .countdowns,
                countdownID: countdown.id
            ))
        }
        return events
    }

    /// Primero las que encajan con lo que la persona todavía no ha probado.
    private static func tipCatalog(
        settings: AppSettings,
        reminders: [Reminder],
        countdowns: [CountdownEvent]
    ) -> [EngagementPlanner.Tip] {
        var tips: [EngagementPlanner.Tip] = []
        if reminders.isEmpty {
            tips.append(.init(
                id: "first-alarm",
                title: appLocalized("Tu primera alarma, en segundos"),
                body: appLocalized("Dile al asistente qué quieres recordar y él la programa."),
                route: .assistant
            ))
        }
        if !settings.teamsDetectionEnabled {
            tips.append(.init(
                id: "calendar",
                title: appLocalized("Que no se te pase ninguna reunión"),
                body: appLocalized("Activa el calendario en Ajustes y cada evento tendrá su alarma."),
                route: .settings
            ))
        }
        if !reminders.contains(where: { $0.challenge != nil }) {
            tips.append(.init(
                id: "challenge",
                title: appLocalized("¿Te cuesta levantarte?"),
                body: appLocalized("Ponle un reto a tu alarma: no se apaga hasta que lo resuelvas."),
                route: .newAlarm
            ))
        }
        if !reminders.contains(where: { $0.category == .birthday }) {
            tips.append(.init(
                id: "birthday",
                title: appLocalized("Que no se te olvide ningún cumpleaños"),
                body: appLocalized("Guárdalos en Calarmi y la alarma sonará cada año."),
                route: .newAlarm
            ))
        }
        if countdowns.isEmpty {
            tips.append(.init(
                id: "countdown",
                title: appLocalized("¿Se viene algo especial?"),
                body: appLocalized("Crea una cuenta regresiva y mira cuánto falta desde tu pantalla de inicio."),
                route: .countdowns
            ))
        }
        tips.append(.init(
            id: "siri",
            title: appLocalized("Pídeselo a Siri"),
            body: appLocalized("Di «Oye Siri, pon una alarma en Calarmi» y listo."),
            route: .alarms
        ))
        tips.append(.init(
            id: "share",
            title: appLocalized("Comparte una alarma"),
            body: appLocalized("Envíasela a alguien y también sonará en su teléfono."),
            route: .alarms
        ))
        tips.append(.init(
            id: "widget",
            title: appLocalized("Tus alarmas de un vistazo"),
            body: appLocalized("Agrega el widget de Calarmi a tu pantalla de inicio."),
            route: .alarms
        ))
        return tips
    }

    // MARK: - Sistema

    private static func makeRequest(for nudge: PlannedNudge) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = nudge.title
        content.body = nudge.body
        content.sound = .default
        content.threadIdentifier = threadID
        // Un evento importa más que una idea en el resumen de notificaciones.
        content.relevanceScore = nudge.kind == .event ? 0.8 : 0.3
        var info: [String: String] = ["engagementRoute": nudge.route.rawValue]
        if let id = nudge.reminderID { info["reminderID"] = id.uuidString }
        if let id = nudge.countdownID { info["countdownID"] = id.uuidString }
        content.userInfo = info

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: nudge.fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(
            identifier: identifierPrefix + nudge.id,
            content: content,
            trigger: trigger
        )
    }

    private static func plannedIDs() -> [String] {
        let planned = defaults.dictionary(forKey: Key.planned) as? [String: Double] ?? [:]
        return Array(planned.keys)
    }

    /// Las ideas programadas cuya hora ya pasó se mostraron: no se repiten
    /// mientras queden otras.
    private static func rememberShownTips(now: Date) {
        let planned = defaults.dictionary(forKey: Key.planned) as? [String: Double] ?? [:]
        let tipPrefix = identifierPrefix + "tip."
        let shownNow = planned
            .filter { $0.key.hasPrefix(tipPrefix) && Date(timeIntervalSince1970: $0.value) <= now }
            .map { String($0.key.dropFirst(tipPrefix.count)) }
        guard !shownNow.isEmpty else { return }
        defaults.set(Array(shownTips().union(shownNow)), forKey: Key.shownTips)
    }

    private static func shownTips() -> Set<String> {
        Set(defaults.stringArray(forKey: Key.shownTips) ?? [])
    }
}
