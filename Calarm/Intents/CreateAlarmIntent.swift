//
//  CreateAlarmIntent.swift
//  Calarm
//
//  App Intent invoked when Siri or Shortcuts asks Calarm to create an alarm.
//  Siri triggers: "Hey Siri, Calarm pon una alarma a las 7", etc.
//

import AlarmKit
import AppIntents
import Foundation
import SwiftData

struct CreateAlarmIntent: AppIntent {
    static let title: LocalizedStringResource = "Crear alarma"
    static let description = IntentDescription(
        "Crea una nueva alarma en Calarmi. Solo la hora es necesaria; el nombre es opcional.",
        categoryName: "Alarmas"
    )
    /// Run silently (no Calarm UI). The result dialog is what Siri speaks back.
    static let openAppWhenRun: Bool = false

    // Both optional so Siri never blocks on a missing name and can still fill the
    // time from the spoken phrase ("…a las 4pm"). When the time is missing (bare
    // "Calarm pon una alarma"), `perform()` asks only for it — never for the name.
    @Parameter(title: "Hora", kind: .dateTime)
    var date: Date?

    @Parameter(title: "Título", description: "Para qué es la alarma (opcional)")
    var titleParam: String?

    @Parameter(title: "Categoría")
    var category: ReminderCategoryAppEnum?

    @Parameter(title: "Aviso", description: "Con cuánta anticipación avisar")
    var leadTime: AlarmLeadTimeAppEnum?

    @Parameter(title: "Repetición", description: "Cada cuánto se repite")
    var recurrence: RecurrenceAppEnum?

    static var parameterSummary: some ParameterSummary {
        Summary("Crear alarma \(\.$titleParam) para \(\.$date)") {
            \.$category
            \.$leadTime
            \.$recurrence
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<AlarmEntity> & ProvidesDialog {
        // The time is the only thing we truly need. If the user didn't say one,
        // ask for it now (a single Siri prompt) — that is the only question the
        // intent is allowed to ask.
        let spokenDate: Date
        if let date {
            spokenDate = date
        } else {
            spokenDate = try await $date.requestValue("¿A qué hora?")
        }

        // The name is never prompted for: creating the alarm in one step matters
        // more than naming it. If the phrase carried a title ("…con nombre
        // Examen") we use it, otherwise the alarm is just "Alarma" and the user
        // renames it in the app if they care.
        let providedTitle = titleParam?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = (providedTitle?.isEmpty == false) ? providedTitle! : appLocalized("Alarma")

        let resolvedCategory = category?.category ?? .reminder
        let resolvedLeadTime = leadTime?.leadTime ?? .atStart
        // "Pon una alarma a las 9" said at 23:00 arrives as today at 09:00 —
        // already gone, so it would never ring. Move it to the next day, and
        // re-read the weekly rule from there so it repeats on the day it rings.
        let spokenRule = recurrence?.rule(basedOn: spokenDate) ?? .once
        let resolvedDate = AlarmSuggestionsService.rollIntoFuture(spokenDate, recurrence: spokenRule)
        let resolvedRecurrence = recurrence?.rule(basedOn: resolvedDate) ?? .once

        // The app's own container (`CalarmModelContainer`), so the reminder shows
        // up in the list at once and syncs to iCloud like one created by hand.
        let context = CalarmModelContainer.shared.mainContext

        let reminder = Reminder(
            title: trimmed,
            date: resolvedDate,
            category: resolvedCategory,
            recurrence: resolvedRecurrence,
            leadTimes: [resolvedLeadTime]
        )
        context.insert(reminder)
        try context.save()

        // Schedule the actual AlarmKit alarm immediately. The user expects the
        // alarm to ring even if they never open the Calarm app after this.
        let alarmStore = AlarmStore()
        let alarmScheduler = AlarmScheduler(store: alarmStore)
        let settings = AppSettings()
        let scheduler = ReminderScheduler(scheduler: alarmScheduler, settings: settings)
        // Ensure permission. If denied, the alarm is still saved and will sync
        // next time the user opens the app and grants permission.
        _ = try? await alarmScheduler.requestAuthorization()
        await scheduler.syncAlarms(for: reminder)
        // Shared invitees and trusted helpers, the widget and Spotlight.
        NotificationCenter.default.post(name: .calarmLocalRemindersChanged, object: reminder.id)
        AlarmIntentActions.didChangeAlarms()

        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        formatter.locale = LocalizationManager.shared.currentLocale
        let formattedDate = formatter.string(from: resolvedDate)

        // Keep the dialog a single localizable string (it already has an English
        // translation in the catalog); the recurrence/lead time are applied to the
        // alarm even though the spoken confirmation stays concise.
        return .result(
            value: AlarmEntity(reminder: reminder),
            dialog: "Listo, alarma '\(trimmed)' creada para \(formattedDate)"
        )
    }
}
