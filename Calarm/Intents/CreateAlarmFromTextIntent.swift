//
//  CreateAlarmFromTextIntent.swift
//  Calarm
//
//  App Intent that accepts a free-form natural-language description and uses
//  Apple Intelligence (Foundation Models) to parse it into a Reminder.
//
//  Example: "Cumple de mi mamá el 15 de marzo todos los años a las 8am, recuérdame 1 día antes"
//    →  title=Cumpleaños de mamá, yearly, leadTimes=[atStart, day1], category=birthday
//

import AppIntents
import Foundation
import SwiftData

struct CreateAlarmFromTextIntent: AppIntent {
    static let title: LocalizedStringResource = "Crear alarma con IA"
    static let description = IntentDescription(
        "Describe la alarma en lenguaje natural y Calarmi la crea con IA.",
        categoryName: "Alarmas"
    )
    static let openAppWhenRun: Bool = false

    @Parameter(
        title: "Instrucción",
        description: "Describe la alarma en lenguaje natural"
    )
    var instruction: String

    static var parameterSummary: some ParameterSummary {
        Summary("Crear alarma con IA: \(\.$instruction)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<AlarmEntity> & ProvidesDialog {
        let trimmed = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw $instruction.needsValueError("¿Qué quieres recordar?")
        }

        let parsed = try await ParseAlarmService.shared.parse(
            trimmed,
            locale: LocalizationManager.shared.currentLocale
        )

        // Map AI output → typed domain values. The shared helper handles both
        // strict ISO (with timezone) and naive forms (interpreted as local).
        let parsedDate = Self.parseAIDate(parsed.dateISO)
            ?? Date().addingTimeInterval(60 * 60)

        let category = ReminderCategory.from(slug: parsed.category) ?? .reminder
        // Naming a day makes the parser fill `weekdays`, which the mapper turns
        // into a weekly rule — but "este lunes 15" / "el 20 a las 8" is a
        // one-off. The chat guards this the same way (CreateReminderTool); the
        // IA shortcut did not, so a single day came out repeating every week.
        let recurrence = Self.resolveRecurrence(
            slug: parsed.recurrence,
            weekdayNames: parsed.weekdays,
            instruction: trimmed
        )
        // A time that already went by today means tomorrow ("a las 9" at 23:00);
        // a weekly rule also snaps onto its first named weekday.
        let resolvedDate = Self.resolveDate(parsedDate, for: recurrence)
        let leadTimes = Self.leadTimes(fromMinutes: parsed.leadTimesMinutes)

        // Persist + schedule, matching CreateAlarmIntent's flow.
        let context = CalarmModelContainer.shared.mainContext
        let reminder = Reminder(
            title: parsed.title,
            date: resolvedDate,
            category: category,
            recurrence: recurrence,
            leadTimes: leadTimes
        )
        context.insert(reminder)
        try context.save()

        let alarmStore = AlarmStore()
        let alarmScheduler = AlarmScheduler(store: alarmStore)
        let settings = AppSettings()
        let scheduler = ReminderScheduler(scheduler: alarmScheduler, settings: settings)
        _ = try? await alarmScheduler.requestAuthorization()
        await scheduler.syncAlarms(for: reminder)
        NotificationCenter.default.post(name: .calarmLocalRemindersChanged, object: reminder.id)
        AlarmIntentActions.didChangeAlarms()

        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        formatter.locale = LocalizationManager.shared.currentLocale
        let formattedDate = formatter.string(from: resolvedDate)

        return .result(
            value: AlarmEntity(reminder: reminder),
            dialog: "Listo, '\(parsed.title)' programada para \(formattedDate)"
        )
    }

    // MARK: - Recurrence & date resolution (shared logic, unit-tested)

    /// The recurrence for the parsed draft. Naming a weekday makes the parser
    /// fill `weekdays`, and the mapper forces weekly — but a single upcoming day
    /// ("este lunes 15", "el 20 a las 8") is a one-off. Mirrors the chat's
    /// `CreateReminderTool` guard so the IA shortcut no longer repeats it weekly.
    @MainActor
    static func resolveRecurrence(slug: String, weekdayNames: [String], instruction: String) -> RecurrenceRule {
        let weekdays = AlarmSuggestionsService.weekdays(fromNames: weekdayNames)
        var rule = AlarmSuggestionsService.recurrence(fromSlug: slug, weekdays: weekdays)
        if case .weekly = rule, AssistantService.meansSingleDay(instruction) {
            rule = .once
        }
        return rule
    }

    /// Rolls the parsed date onto its next occurrence, then snaps onto a named
    /// weekday ONLY when the rule is weekly — a one-off keeps the day it was
    /// given instead of being pushed forward to a weekday.
    @MainActor
    static func resolveDate(
        _ date: Date,
        for rule: RecurrenceRule,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let rolled = AlarmSuggestionsService.rollIntoFuture(date, recurrence: rule, now: now, calendar: calendar)
        if case .weekly(_, let weekdays) = rule {
            return AlarmSuggestionsService.snap(rolled, toFirstOf: weekdays, calendar: calendar)
        }
        return rolled
    }

    // MARK: - Mappers

    /// Parses ISO 8601 dates from the AI, interpreting timezone-less strings
    /// as the user's local time (Apple's on-device model often omits offset).
    /// A bare calendar day ("2026-03-15") with no time defaults to 09:00 local
    /// — never midnight, which would wake the user — instead of falling back to
    /// "now + 1 h".
    static func parseAIDate(_ raw: String, timeZone: TimeZone = .current) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let strict = ISO8601DateFormatter()
        strict.formatOptions = [.withInternetDateTime]
        if let date = strict.date(from: trimmed) { return date }

        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        local.timeZone = timeZone
        for fmt in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm"] {
            local.dateFormat = fmt
            if let date = local.date(from: trimmed) { return date }
        }
        // Date with no time → that day at 09:00 local.
        local.dateFormat = "yyyy-MM-dd"
        if let day = local.date(from: trimmed) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
        }
        return nil
    }

    /// Snaps the AI's free-form minute counts onto the closest fixed
    /// `AlarmLeadTime` cases. Anything past 1 day rounds down to 1 day.
    private static func leadTimes(fromMinutes minutes: [Int]) -> [AlarmLeadTime] {
        guard !minutes.isEmpty else { return [.atStart] }
        let allCases = AlarmLeadTime.allCases
        let mapped = minutes.compactMap { mins -> AlarmLeadTime? in
            let seconds = max(0, mins) * 60
            return allCases.min { lhs, rhs in
                abs(lhs.rawValue - seconds) < abs(rhs.rawValue - seconds)
            }
        }
        // Dedupe while preserving order.
        var seen = Set<AlarmLeadTime>()
        let unique = mapped.filter { seen.insert($0).inserted }
        return unique.isEmpty ? [.atStart] : unique
    }

}
