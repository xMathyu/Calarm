//
//  IntentAndChatFixTests.swift
//  CalarmTests
//
//  Covers three reported-bug fixes:
//   • the "crear alarma con IA" shortcut no longer forces a one-off onto a
//     weekly repeat when the user names a single day (it now guards the same
//     way the chat already did),
//   • parseAIDate handles a date with no time (→ 09:00 local, not a fallback),
//   • the chat's false-"ya la creé" guard catches more phrasings and is no
//     longer shielded by a read-only lookup.
//

import Foundation
import Testing
@testable import Calarm

@MainActor
struct IntentAndChatFixTests {

    // MARK: - Bug A: a single named day must stay a one-off

    @Test func singleNamedDayStaysOnce() {
        // "este lunes 15": the parser fills weekdays, the mapper would force
        // weekly, but the user meant one time only.
        let rule = CreateAlarmFromTextIntent.resolveRecurrence(
            slug: "weekly",
            weekdayNames: ["monday"],
            instruction: "ponme una alarma este lunes 15 a las 8"
        )
        #expect(rule == .once)
    }

    @Test func singleNamedDayWithOnceSlugStaysOnce() {
        let rule = CreateAlarmFromTextIntent.resolveRecurrence(
            slug: "once",
            weekdayNames: ["monday"],
            instruction: "el lunes a las 8 una sola vez"
        )
        #expect(rule == .once)
    }

    @Test func repeatingWeekdayStaysWeekly() {
        // "todos los lunes" is genuinely weekly and must NOT be downgraded.
        let rule = CreateAlarmFromTextIntent.resolveRecurrence(
            slug: "weekly",
            weekdayNames: ["monday"],
            instruction: "ponme una alarma todos los lunes a las 8"
        )
        #expect(rule == .weekly(interval: 1, weekdays: [.monday]))
    }

    @Test func plainRecurrenceWithoutNamedDaysIsUntouched() {
        #expect(
            CreateAlarmFromTextIntent.resolveRecurrence(
                slug: "yearly", weekdayNames: [], instruction: "cumple de mamá el 15 de marzo todos los años"
            ) == .yearly(interval: 1)
        )
        #expect(
            CreateAlarmFromTextIntent.resolveRecurrence(
                slug: "once", weekdayNames: [], instruction: "mañana a las 8"
            ) == .once
        )
    }

    // MARK: - resolveDate: snap only for weekly, leave one-offs on their day

    @Test func resolveDateDoesNotSnapAOneOff() {
        // 2026-08-07 is a Friday. A one-off on Friday stays on Friday — snap is
        // weekly-only now, so a single day is never pushed onto a weekday.
        let friday = date("2026-08-07 09:00")
        let resolved = CreateAlarmFromTextIntent.resolveDate(
            friday, for: .once, now: date("2026-08-07 07:00"), calendar: calendar
        )
        #expect(resolved == friday)
    }

    @Test func resolveDateSnapsAWeeklyRuleOntoItsWeekday() {
        // Friday, weekly on Monday → next Monday 2026-08-10.
        let friday = date("2026-08-07 09:00")
        let resolved = CreateAlarmFromTextIntent.resolveDate(
            friday,
            for: .weekly(interval: 1, weekdays: [.monday]),
            now: date("2026-08-07 07:00"),
            calendar: calendar
        )
        #expect(resolved == date("2026-08-10 09:00"))
    }

    @Test func resolveDateKeepsAStillFutureTimeToday() {
        // Bug B regression: "hoy a las 9" at 07:00 stays today, never tomorrow.
        let todayNine = date("2026-08-07 09:00")
        let resolved = CreateAlarmFromTextIntent.resolveDate(
            todayNine, for: .once, now: date("2026-08-07 07:00"), calendar: calendar
        )
        #expect(resolved == todayNine)
    }

    @Test func resolveDateRollsAPassedOneOffToTomorrow() {
        // A time that already elapsed today can only mean tomorrow.
        let todayNine = date("2026-08-07 09:00")
        let resolved = CreateAlarmFromTextIntent.resolveDate(
            todayNine, for: .once, now: date("2026-08-07 10:00"), calendar: calendar
        )
        #expect(resolved == date("2026-08-08 09:00"))
    }

    // MARK: - Bug B: parseAIDate

    @Test func parseAIDateReadsNaiveLocalDatetime() {
        let tz = TimeZone(identifier: "America/Mexico_City")!
        #expect(CreateAlarmFromTextIntent.parseAIDate("2026-03-15T08:30:00", timeZone: tz) == date("2026-03-15 08:30"))
    }

    @Test func parseAIDateDefaultsADateWithNoTimeTo9am() {
        let tz = TimeZone(identifier: "America/Mexico_City")!
        #expect(CreateAlarmFromTextIntent.parseAIDate("2026-03-15", timeZone: tz) == date("2026-03-15 09:00"))
    }

    @Test func parseAIDateRejectsGarbage() {
        #expect(CreateAlarmFromTextIntent.parseAIDate("not a date") == nil)
    }

    // MARK: - Bug C: the chat's "ya la creé" guard

    @Test func claimsChangeCatchesTheQuedoListaFamily() {
        #expect(AssistantService.claimsChange("Listo, tu alarma quedó lista para mañana a las 8."))
        #expect(AssistantService.claimsChange("Ya quedó programada para el lunes."))
        #expect(AssistantService.claimsChange("Ya la dejé puesta."))
        #expect(AssistantService.claimsChange("Ya la programé para el lunes."))
        #expect(AssistantService.claimsChange("You're all set for tomorrow at 8."))
        // And the forms it already knew.
        #expect(AssistantService.claimsChange("Creé la alarma del dentista."))
        #expect(AssistantService.claimsChange("Se creó la alarma."))
    }

    @Test func claimsChangeIgnoresPlainListingAnswers() {
        // Descriptions of existing alarms must NOT read as a just-made change,
        // or every "¿qué tengo hoy?" would trigger a false repair.
        #expect(!AssistantService.claimsChange("Tienes una alarma programada para las 8."))
        #expect(!AssistantService.claimsChange("El dentista está programado a las 8."))
        #expect(!AssistantService.claimsChange("Tu próxima alarma es mañana a las 9."))
        #expect(!AssistantService.claimsChange("¿Quieres que la cree para mañana?"))
    }

    @Test func needsRepairNoLongerShieldedByAReadOnlyLookup() {
        // The model searched first, then falsely claimed it created the alarm.
        #expect(
            AssistantService.needsRepair(
                reply: "Ya la programé para el lunes.",
                calledTools: ["search_reminders"],
                previousTurnChangedAlarms: false
            )
        )
        // An actual create is trusted — no repair.
        #expect(
            !AssistantService.needsRepair(
                reply: "Ya la programé para el lunes.",
                calledTools: ["create_reminder"],
                previousTurnChangedAlarms: false
            )
        )
        // A recap right after a creating turn is not a false claim.
        #expect(
            !AssistantService.needsRepair(
                reply: "Se crearon dos alarmas.",
                calledTools: [],
                previousTurnChangedAlarms: true
            )
        )
    }

    // MARK: - Helpers

    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Mexico_City") ?? .current
        return cal
    }

    private func date(_ string: String) -> Date {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: string)!
    }
}
