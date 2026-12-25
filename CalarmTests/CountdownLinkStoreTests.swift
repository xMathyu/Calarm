//
//  CountdownLinkStoreTests.swift
//  CalarmTests
//

import Foundation
import Testing
@testable import Calarm

/// La unión de una alarma con su cuenta regresiva: se recuerda, sobrevive a
/// volver a abrir la app y se suelta al borrar la cuenta (sin tocar las demás).
@MainActor
struct CountdownLinkStoreTests {

    /// Un UserDefaults propio por prueba, para no tocar el de la app.
    private func makeDefaults() -> UserDefaults {
        let suite = "CountdownLinkStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func linksBothWays() {
        let store = CountdownLinkStore(defaults: makeDefaults())
        let countdown = UUID()
        let first = UUID()
        let second = UUID()

        store.link(first, to: countdown)
        store.link(second, to: countdown)

        #expect(store.countdownID(for: first) == countdown)
        #expect(store.reminderIDs(for: countdown) == [first, second])
        #expect(store.countdownID(for: UUID()) == nil)
    }

    @Test func survivesRelaunch() {
        let defaults = makeDefaults()
        let countdown = UUID()
        let reminder = UUID()
        CountdownLinkStore(defaults: defaults).link(reminder, to: countdown)

        #expect(CountdownLinkStore(defaults: defaults).countdownID(for: reminder) == countdown)
    }

    @Test func deletingCountdownOnlyUnlinksItsAlarms() {
        let store = CountdownLinkStore(defaults: makeDefaults())
        let concert = UUID()
        let trip = UUID()
        let concertAlarm = UUID()
        let tripAlarm = UUID()
        store.link(concertAlarm, to: concert)
        store.link(tripAlarm, to: trip)

        store.forgetCountdown(concert)

        #expect(store.countdownID(for: concertAlarm) == nil)
        #expect(store.countdownID(for: tripAlarm) == trip)
    }

    @Test func remembersWhoEachAlarmIsFor() {
        let defaults = makeDefaults()
        let store = CountdownLinkStore(defaults: defaults)
        let concert = UUID()
        let everyone = UUID()
        let mine = UUID()
        store.link(everyone, to: concert)
        store.link(mine, to: concert)
        store.setForEveryone(true, reminderID: everyone)
        // Una alarma suelta no puede ser «para todos»: no hay con quién.
        store.setForEveryone(true, reminderID: UUID())

        let reopened = CountdownLinkStore(defaults: defaults)
        #expect(reopened.isForEveryone(everyone))
        #expect(!reopened.isForEveryone(mine))
        #expect(reopened.everyoneIDs(for: concert) == [everyone])
        #expect(reopened.forEveryone.count == 1)

        reopened.setForEveryone(false, reminderID: everyone)
        #expect(CountdownLinkStore(defaults: defaults).everyoneIDs(for: concert).isEmpty)
    }

    @Test func forgettingClearsTheMarkToo() {
        let store = CountdownLinkStore(defaults: makeDefaults())
        let concert = UUID()
        let first = UUID()
        let second = UUID()
        for id in [first, second] {
            store.link(id, to: concert)
            store.setForEveryone(true, reminderID: id)
        }

        store.forgetReminder(first)
        #expect(store.countdownID(for: first) == nil)
        #expect(store.everyoneIDs(for: concert) == [second])

        store.forgetCountdown(concert)
        #expect(store.forEveryone.isEmpty)
    }
}
