//
//  SameAlarmOwnersTests.swift
//  CalarmTests
//

import Foundation
import Testing
@testable import Calarm

/// «Detener» y «Posponer» callan lo demás de la misma alarma. Con reto, la
/// alarma y sus refuerzos van con dueños distintos, y los dos tienen que
/// contar como la misma (reportado el 2026-12-11: tras «Detener», los
/// refuerzos seguían sonando).
@MainActor
struct SameAlarmOwnersTests {

    @Test func mainOwnerIncludesItsBackups() {
        let id = UUID()
        let main = ReminderScheduler.ownerID(forReminderID: id)
        let backup = ReminderScheduler.backupOwnerID(forReminderID: id)

        #expect(AlarmScheduler.ownerIDsOfSameAlarm(as: main) == [main, backup])
    }

    @Test func backupOwnerIncludesTheMainAlarm() {
        let id = UUID()
        let main = ReminderScheduler.ownerID(forReminderID: id)
        let backup = ReminderScheduler.backupOwnerID(forReminderID: id)

        #expect(AlarmScheduler.ownerIDsOfSameAlarm(as: backup) == [main, backup])
    }

    /// Otra alarma de Calarm no entra: solo se calla lo de la que se detuvo.
    @Test func otherAlarmsStayOut() {
        let owners = AlarmScheduler.ownerIDsOfSameAlarm(as: ReminderScheduler.ownerID(forReminderID: UUID()))
        let other = ReminderScheduler.ownerID(forReminderID: UUID())

        #expect(!owners.contains(other))
    }

    /// Las del calendario no tienen refuerzos: van solas.
    @Test func calendarOwnerStaysAlone() {
        let owner = SyncCoordinator.ownerIDPrefix + "evento-123"

        #expect(AlarmScheduler.ownerIDsOfSameAlarm(as: owner) == [owner])
    }
}
