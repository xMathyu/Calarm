//
//  AddedScheduleTests.swift
//  CalarmTests
//
//  «No suenan los horarios extra» (2026-12-15): un horario recién agregado, con
//  una hora de hoy, no sonaba hasta mañana. Mismos casos que
//  `AddedScheduleTest` en Android.
//

import Foundation
import Testing
@testable import Calarm

struct AddedScheduleTests {

    @Test func keepsTheRuleAndStartsAnHourLaterTheSameDay() {
        let added = AlarmSchedule.added(after: date("2026-12-15 11:00"), recurrence: .daily(interval: 1))
        #expect(added.date == date("2026-12-15 12:00"))
        #expect(added.recurrence == .daily(interval: 1))
    }

    @Test func dailyExtraRingsTheSameDay() {
        // Diaria a las 11 (la fecha no se ve, solo la hora) y otro horario a las 20.
        let extra = withTime(20, .added(after: date("2026-12-15 11:00"), recurrence: .daily(interval: 1)))
        #expect(next(extra, after: date("2026-12-15 11:00")) == date("2026-12-15 20:00"))
    }

    @Test func onceExtraRingsTheSameDay() {
        let extra = withTime(20, .added(after: date("2026-12-15 11:00"), recurrence: .once))
        #expect(next(extra, after: date("2026-12-15 11:00")) == date("2026-12-15 20:00"))
    }

    @Test func weeklyExtraRingsThisWeek() {
        // Martes 15: semanal martes y jueves a las 11, otro horario a las 20.
        let rule = RecurrenceRule.weekly(interval: 1, weekdays: [.tuesday, .thursday])
        let extra = withTime(20, .added(after: date("2026-12-15 11:00"), recurrence: rule))
        #expect(next(extra, after: date("2026-12-15 11:00")) == date("2026-12-15 20:00"))
    }

    // MARK: - Helpers

    /// Lo que hace el selector de hora del editor: cambia la hora y conserva el día.
    private func withTime(_ hour: Int, _ schedule: AlarmSchedule) -> AlarmSchedule {
        var changed = schedule
        changed.date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: schedule.date)!
        return changed
    }

    private func next(_ schedule: AlarmSchedule, after now: Date) -> Date? {
        RecurrenceEngine.nextOccurrences(
            rule: schedule.recurrence, baseDate: schedule.date, count: 1, now: now, calendar: calendar
        ).first
    }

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
