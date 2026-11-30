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
}
