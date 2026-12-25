//
//  CountdownAlarmsTests.swift
//  CalarmTests
//
//  Las alarmas de una cuenta regresiva: la que suena a la hora del evento, las
//  «para todos» que viajan con la cuenta, y qué hace cada teléfono con ellas.
//

import Foundation
import Testing
@testable import Calarm

struct CountdownAlarmsTests {
    private static let lima: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }()

    private static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        lima.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private static let now = date(2026, 12, 25, 18)
    private static let concert = CountdownAlarms.EventTime(date: date(2027, 1, 15, 21), repeatsYearly: false)
    private static let birthday = CountdownAlarms.EventTime(date: date(1990, 3, 5, 9, 30), repeatsYearly: true)

    private static func rings(_ event: CountdownAlarms.EventTime, _ date: Date, _ rule: RecurrenceRule, others: Bool = false) -> Bool {
        CountdownAlarms.rings(
            with: event, alarmDate: date, recurrence: rule, hasOtherSchedules: others, now: now, calendar: lima
        )
    }

    // MARK: - La alarma a la hora del evento

    @Test func timeAlarmIDIsStableAndReversible() {
        let countdown = UUID()
        let alarm = CountdownAlarms.timeAlarmID(for: countdown)
        #expect(alarm != countdown)
        #expect(alarm == CountdownAlarms.timeAlarmID(for: countdown))
        #expect(CountdownAlarms.timeAlarmID(for: alarm) == countdown)
        // Sigue siendo un UUID de versión 4: el tercer grupo empieza por 4.
        #expect(alarm.uuidString.split(separator: "-")[2].first == "4")
    }

    @Test func alarmAtTheEventTimeIsRecognized() {
        #expect(Self.rings(Self.concert, Self.date(2027, 1, 15, 21), .once))
        // Segundos de diferencia: el selector de hora no los enseña.
        #expect(Self.rings(Self.concert, Self.date(2027, 1, 15, 21).addingTimeInterval(20), .once))
        #expect(!Self.rings(Self.concert, Self.date(2027, 1, 15, 20), .once))
        #expect(!Self.rings(Self.concert, Self.date(2027, 1, 15, 21), .daily(interval: 1)))
        #expect(!Self.rings(Self.concert, Self.date(2027, 1, 15, 21), .yearly(interval: 1)))
        // Con más horarios es una alarma de la persona: no se mueve ni se borra.
        #expect(!Self.rings(Self.concert, Self.date(2027, 1, 15, 21), .once, others: true))
    }

    @Test func yearlyEventMatchesAnyYear() {
        #expect(Self.rings(Self.birthday, Self.date(1990, 3, 5, 9, 30), .yearly(interval: 1)))
        #expect(Self.rings(Self.birthday, Self.date(2027, 3, 5, 9, 30), .yearly(interval: 1)))
        #expect(Self.rings(Self.birthday, Self.date(2027, 3, 5, 9, 30), .once))
        #expect(!Self.rings(Self.birthday, Self.date(2028, 3, 5, 9, 30), .once))
        #expect(!Self.rings(Self.birthday, Self.date(2027, 3, 5, 9, 31), .yearly(interval: 1)))
        #expect(!Self.rings(Self.birthday, Self.date(2027, 3, 5, 9, 30), .yearly(interval: 2)))
        // Un 29 de febrero cae el 28 en los años que no son bisiestos.
        let leap = CountdownAlarms.EventTime(date: Self.date(2024, 2, 29, 8), repeatsYearly: true)
        let next = leap.target(now: Self.now, calendar: Self.lima)
        #expect(Self.lima.isDate(next, equalTo: Self.date(2027, 2, 28, 8), toGranularity: .minute))
        #expect(Self.rings(leap, Self.date(2027, 2, 28, 8), .yearly(interval: 1)))
    }

    @Test func onlyRingsIfStillAhead() {
        #expect(Self.concert.canRing(now: Self.now))
        #expect(Self.birthday.canRing(now: Self.now))
        #expect(!CountdownAlarms.EventTime(date: Self.date(2026, 12, 25, 17), repeatsYearly: false).canRing(now: Self.now))
        #expect(CountdownAlarms.recurrence(for: Self.concert) == .once)
        #expect(CountdownAlarms.recurrence(for: Self.birthday) == .yearly(interval: 1))
        #expect(Self.birthday.target(now: Self.now, calendar: Self.lima) == Self.date(2027, 3, 5, 9, 30))
    }

    // MARK: - Dueño con dos teléfonos

    private let a = UUID(), b = UUID(), c = UUID()

    @Test func otherDevicesAlarmIsAdoptedNotErased() {
        // El iPad no sabía que `b` es para todos: la aprende.
        let merge = CountdownAlarms.ownerMerge(document: [a, b], known: [a], marked: [a], existing: [a, b])
        #expect(merge == .init(adopt: [b]))
    }

    @Test func alarmStillDownloadingIsKept() {
        let merge = CountdownAlarms.ownerMerge(document: [a, b], known: [a], marked: [a], existing: [a])
        #expect(merge == .init(keep: [b]))
        #expect(!CountdownAlarms.needsPush(document: [a, b], local: [a], keep: merge.keep))
    }

    @Test func madePersonalHereIsNotAdoptedBack() {
        // Se quitó aquí y la subida falló: no vuelve, y hay que subir otra vez.
        let merge = CountdownAlarms.ownerMerge(document: [a, b], known: [a, b], marked: [a], existing: [a, b])
        #expect(merge == .init())
        #expect(CountdownAlarms.needsPush(document: [a, b], local: [a], keep: merge.keep))
    }

    @Test func madePersonalElsewhereIsReleased() {
        let merge = CountdownAlarms.ownerMerge(document: [a], known: [a, b], marked: [a, b], existing: [a, b])
        #expect(merge == .init(release: [b]))
        // Una recién marcada aquí, que todavía no subió, no se suelta.
        let fresh = CountdownAlarms.ownerMerge(document: [a], known: [a], marked: [a, c], existing: [a, c])
        #expect(fresh == .init())
        #expect(CountdownAlarms.needsPush(document: [a], local: [a, c], keep: []))
    }

    @Test func deletedAlarmLeavesTheShare() {
        // Borrada desde otro teléfono del dueño: llegó por iCloud como que ya no está.
        let merge = CountdownAlarms.ownerMerge(document: [a, b], known: [a, b], marked: [a, b], existing: [a])
        #expect(merge.keep.isEmpty)
        #expect(CountdownAlarms.needsPush(document: [a, b], local: [a], keep: merge.keep))
    }

    @Test func emptyDatabaseNeverErasesGuestsAlarms() {
        // Teléfono recién restaurado: iCloud todavía no trajo ninguna alarma.
        let merge = CountdownAlarms.ownerMerge(document: [a, b], known: [a, b], marked: [a, b], existing: [])
        #expect(merge.keep == [a, b])
        #expect(!CountdownAlarms.needsPush(document: [a, b], local: [], keep: merge.keep))
        // Pero borrar aquí la única alarma que había sí la quita.
        let deleted = CountdownAlarms.ownerMerge(document: [a], known: [a], marked: [], existing: [])
        #expect(deleted.keep.isEmpty)
        #expect(CountdownAlarms.needsPush(document: [a], local: [], keep: deleted.keep))
    }

    @Test func shareWrittenByAnOldVersion() {
        // Sin la lista: no se suelta nada, y se vuelve a subir si aquí hay alarmas.
        #expect(CountdownAlarms.ownerMerge(document: nil, known: [a], marked: [a], existing: [a]) == .init())
        #expect(CountdownAlarms.needsPush(document: nil, local: [a], keep: []))
        #expect(!CountdownAlarms.needsPush(document: nil, local: [], keep: []))
    }

    // MARK: - Invitado

    @Test func guestGetsTheAlarms() {
        let plan = CountdownAlarms.guestPlan(document: [a, b, a], current: [], sharedOnTheirOwn: [], deletedByMe: [])
        #expect(plan.apply == [a, b])
        #expect(plan.remove.isEmpty)
        #expect(plan.present == [a, b])
    }

    @Test func guestLosesTheOnesTheOwnerRemoved() {
        let plan = CountdownAlarms.guestPlan(document: [a], current: [a, b], sharedOnTheirOwn: [], deletedByMe: [])
        #expect(plan.apply == [a])
        #expect(plan.remove == [b])
    }

    @Test func alarmTheGuestDeletedStaysAway() {
        let plan = CountdownAlarms.guestPlan(document: [a, b], current: [a], sharedOnTheirOwn: [], deletedByMe: [b])
        #expect(plan.apply == [a])
        #expect(plan.remove.isEmpty)
        // Sigue en el share: su marca de borrado tiene que durar.
        #expect(plan.present == [a, b])
    }

    @Test func alarmAlsoSharedOnItsOwnIsNotDuplicated() {
        let plan = CountdownAlarms.guestPlan(document: [a, b], current: [a], sharedOnTheirOwn: [a, c], deletedByMe: [])
        #expect(plan.apply == [b])
        #expect(plan.remove.isEmpty)
    }

    @Test func oldOwnerVersionRemovesNothing() {
        let plan = CountdownAlarms.guestPlan(document: nil, current: [a, b], sharedOnTheirOwn: [], deletedByMe: [])
        #expect(plan == .init(present: [a, b]))
    }

    @Test func guestHasACap() {
        let many = (0..<30).map { _ in UUID() }
        let plan = CountdownAlarms.guestPlan(document: many, current: [], sharedOnTheirOwn: [], deletedByMe: [])
        #expect(plan.apply == Array(many.prefix(CountdownAlarms.maxShared)))
    }
}
