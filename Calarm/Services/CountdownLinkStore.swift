//
//  CountdownLinkStore.swift
//  Calarm
//
//  A qué cuenta regresiva pertenece cada alarma: las que se crean con «Poner una
//  alarma para ese día», y la alarma desde la que se crea una cuenta. Así el
//  detalle de la cuenta enseña sus alarmas, y la alarma, su cuenta.
//
//  Es de ESTE dispositivo (igual que en Android): no viaja a lo compartido —los
//  invitados de la cuenta no reciben sus alarmas— ni a iCloud. En UserDefaults,
//  como `ShareLeadTimesStore`, para no sumar una propiedad de SwiftData, que
//  obligaría a desplegar otra vez el esquema de CloudKit en Production.
//
//  `@Observable`: las pantallas que lo leen se redibujan al unir o soltar.
//

import Foundation
import Observation

@MainActor
@Observable
final class CountdownLinkStore {
    static let shared = CountdownLinkStore()

    private static let key = "calarm.countdownLinks"

    /// id de la alarma → id de su cuenta regresiva.
    private(set) var links: [UUID: UUID]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.links = Self.load(from: defaults)
    }

    /// La cuenta regresiva de una alarma, si tiene.
    func countdownID(for reminderID: UUID) -> UUID? {
        links[reminderID]
    }

    /// Las alarmas de una cuenta regresiva (pueden incluir alarmas ya borradas:
    /// quien pregunta cruza con las que existen).
    func reminderIDs(for countdownID: UUID) -> Set<UUID> {
        Set(links.compactMap { $0.value == countdownID ? $0.key : nil })
    }

    func link(_ reminderID: UUID, to countdownID: UUID) {
        guard links[reminderID] != countdownID else { return }
        links[reminderID] = countdownID
        persist()
    }

    /// Se borró la cuenta: sus alarmas no se borran, siguen sonando ya sueltas.
    func forgetCountdown(_ countdownID: UUID) {
        let kept = links.filter { $0.value != countdownID }
        guard kept.count != links.count else { return }
        links = kept
        persist()
    }

    // MARK: - Storage

    private func persist() {
        var raw: [String: String] = [:]
        for (reminder, countdown) in links {
            raw[reminder.uuidString] = countdown.uuidString
        }
        defaults.set(raw, forKey: Self.key)
    }

    private static func load(from defaults: UserDefaults) -> [UUID: UUID] {
        guard let raw = defaults.dictionary(forKey: key) as? [String: String] else { return [:] }
        var map: [UUID: UUID] = [:]
        for (reminder, countdown) in raw {
            if let r = UUID(uuidString: reminder), let c = UUID(uuidString: countdown) {
                map[r] = c
            }
        }
        return map
    }
}
