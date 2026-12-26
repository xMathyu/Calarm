//
//  CountdownLinkStore.swift
//  Calarm
//
//  A qué cuenta regresiva pertenece cada alarma: las que se crean con «Poner una
//  alarma para ese día», y la alarma desde la que se crea una cuenta. Así el
//  detalle de la cuenta enseña sus alarmas, y la alarma, su cuenta.
//
//  Y para quién es cada una: solo para mí (lo de siempre) o «para todos», las
//  que viajan con la cuenta a sus invitados (`CountdownAlarms`).
//
//  Es de ESTE dispositivo (igual que en Android): no viaja a iCloud. En
//  UserDefaults, como `ShareLeadTimesStore`, para no sumar una propiedad de
//  SwiftData, que obligaría a desplegar otra vez el esquema de CloudKit en
//  Production. Otro dispositivo de la misma persona aprende las «para todos» del
//  propio share (`CountdownAlarms.ownerMerge`) y reconoce la alarma a la hora
//  del evento por su id (`CountdownAlarms.timeAlarmID`).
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
    private static let everyoneKey = "calarm.countdownAlarmsForEveryone"

    /// id de la alarma → id de su cuenta regresiva.
    private(set) var links: [UUID: UUID]
    /// Las alarmas propias que suenan a todos los de su cuenta regresiva.
    private(set) var forEveryone: Set<UUID>

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.links = Self.load(from: defaults)
        self.forEveryone = Set((defaults.stringArray(forKey: Self.everyoneKey) ?? []).compactMap(UUID.init(uuidString:)))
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

    /// Si una alarma suena a todos los de su cuenta regresiva.
    func isForEveryone(_ reminderID: UUID) -> Bool {
        forEveryone.contains(reminderID)
    }

    /// Las alarmas «para todos» de una cuenta regresiva.
    func everyoneIDs(for countdownID: UUID) -> Set<UUID> {
        reminderIDs(for: countdownID).intersection(forEveryone)
    }

    /// Solo tiene efecto en una alarma unida a una cuenta.
    func setForEveryone(_ value: Bool, reminderID: UUID) {
        guard links[reminderID] != nil, forEveryone.contains(reminderID) != value else { return }
        if value { forEveryone.insert(reminderID) } else { forEveryone.remove(reminderID) }
        persist()
    }

    /// Se borró la alarma.
    func forgetReminder(_ reminderID: UUID) {
        guard links[reminderID] != nil || forEveryone.contains(reminderID) else { return }
        links[reminderID] = nil
        forEveryone.remove(reminderID)
        persist()
    }

    /// Se borró la cuenta: sus alarmas no se borran, siguen sonando ya sueltas.
    func forgetCountdown(_ countdownID: UUID) {
        let kept = links.filter { $0.value != countdownID }
        guard kept.count != links.count else { return }
        links = kept
        forEveryone.formIntersection(kept.keys)
        persist()
    }

    // MARK: - Storage

    private func persist() {
        var raw: [String: String] = [:]
        for (reminder, countdown) in links {
            raw[reminder.uuidString] = countdown.uuidString
        }
        defaults.set(raw, forKey: Self.key)
        defaults.set(forEveryone.map(\.uuidString).sorted(), forKey: Self.everyoneKey)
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
