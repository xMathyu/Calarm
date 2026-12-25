//
//  CountdownAlarms.swift
//  Calarm
//
//  Las reglas de las alarmas de una cuenta regresiva, sin red ni SwiftData para
//  poder probarlas:
//
//  - La alarma «a la hora del evento»: la que se crea sola cuando la cuenta
//    tiene hora, y que se mueve con ella.
//  - Las alarmas «para todos»: viajan dentro del mismo share de la cuenta
//    (`shares/{id}.countdown.alarms`) y suenan en el teléfono de cada invitado.
//    Las demás son solo de quien las pone y no salen de su teléfono.
//
//  Quién hace qué lo deciden las reglas de Firestore: solo el dueño del share
//  escribe su contenido, así que solo él pone alarmas para todos.
//

import Foundation

nonisolated enum CountdownAlarms {
    /// Tope de alarmas para todos por cuenta: el documento del share tiene un
    /// tamaño máximo, y cada invitado las programa todas.
    static let maxShared = 20

    // MARK: - La alarma a la hora del evento

    /// El id de la alarma que se crea sola a la hora del evento. Sale del de la
    /// cuenta, así que otro dispositivo de la misma persona (donde llega por
    /// iCloud sin la unión de `CountdownLinkStore`) sabe cuál es, y no se crea
    /// dos veces. Es reversible: aplicarla otra vez devuelve el id de la cuenta.
    static func timeAlarmID(for countdownID: UUID) -> UUID {
        // Los medios bytes de versión y variante (6 y 8) quedan como estaban.
        let mask: [UInt8] = [
            0xCA, 0x1A, 0x27, 0x31, 0x5E, 0x0C, 0x0A, 0x7D,
            0x1B, 0x64, 0xE3, 0x92, 0x48, 0xB5, 0x2F, 0xD6,
        ]
        var bytes = withUnsafeBytes(of: countdownID.uuid) { Array($0) }
        for index in bytes.indices { bytes[index] ^= mask[index] }
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    /// Cuándo es un evento con hora.
    struct EventTime: Equatable, Sendable {
        var date: Date
        var repeatsYearly: Bool

        /// La vez hacia la que se cuenta ahora (la próxima, si vuelve cada año).
        func target(now: Date, calendar: Calendar = .current) -> Date {
            CountdownMath.target(date: date, includesTime: true, repeatsYearly: repeatsYearly, now: now, calendar: calendar)
        }

        /// Si una alarma puesta a esa hora todavía va a sonar.
        func canRing(now: Date) -> Bool {
            repeatsYearly || date > now
        }
    }

    /// La regla de la alarma a la hora del evento.
    static func recurrence(for event: EventTime) -> RecurrenceRule {
        event.repeatsYearly ? .yearly(interval: 1) : .once
    }

    /// Si una alarma suena justo a la hora del evento: es la que enciende y apaga
    /// «Alarma a esa hora», y la que se mueve cuando el evento cambia. Una con
    /// más horarios, o que se repite de otra forma, es otra cosa y no se toca.
    static func rings(
        with event: EventTime,
        alarmDate: Date,
        recurrence: RecurrenceRule,
        hasOtherSchedules: Bool,
        now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard !hasOtherSchedules else { return false }
        func sameMinute(_ a: Date, _ b: Date) -> Bool {
            calendar.isDate(a, equalTo: b, toGranularity: .minute)
        }
        switch recurrence {
        case .once:
            // También la de «Poner una alarma para ese día» en un cumpleaños:
            // suena la próxima vez y ya.
            return sameMinute(alarmDate, event.date) || sameMinute(alarmDate, event.target(now: now, calendar: calendar))
        case .yearly(let interval) where interval <= 1:
            guard event.repeatsYearly else { return false }
            // El aniversario del año de la alarma (un 29 de febrero cae el 28).
            let sameYear = event.target(now: calendar.startOfDay(for: alarmDate), calendar: calendar)
            return sameMinute(alarmDate, sameYear)
                || calendar.dateComponents([.month, .day, .hour, .minute], from: alarmDate)
                == calendar.dateComponents([.month, .day, .hour, .minute], from: event.date)
        default:
            return false
        }
    }

    // MARK: - Dueño

    /// Qué hace un dispositivo del dueño con las alarmas para todos que ya están
    /// en el share, antes de volver a escribirlo. Un dueño con dos teléfonos tiene
    /// la marca «para todos» en cada uno por separado: sin esto, el que no la
    /// conoce borraría las alarmas de los invitados al editar la cuenta.
    struct OwnerMerge: Equatable, Sendable {
        /// Las puso otro dispositivo suyo y aquí ya llegó la alarma: se marcan.
        var adopt: Set<UUID> = []
        /// Otro dispositivo suyo la quitó de «para todos»: se desmarca.
        var release: Set<UUID> = []
        /// Están en el share y aquí todavía no llegó la alarma: se dejan tal cual.
        var keep: Set<UUID> = []
    }

    /// - Parameters:
    ///   - document: los ids que trae el share; nil = no trae la lista (lo
    ///     escribió una versión que no la conoce).
    ///   - known: las que este dispositivo ya vio en el share con su marca puesta.
    ///   - marked: las que aquí están marcadas «para todos».
    ///   - existing: las alarmas propias que hay en este dispositivo.
    static func ownerMerge(document: Set<UUID>?, known: Set<UUID>, marked: Set<UUID>, existing: Set<UUID>) -> OwnerMerge {
        guard let document else { return OwnerMerge() }
        var merge = OwnerMerge(
            // Conocida y sin marca: se quitó aquí, y falta subirlo.
            adopt: document.intersection(existing).subtracting(marked).subtracting(known),
            release: marked.intersection(known).subtracting(document),
            keep: document.subtracting(existing).subtracting(known)
        )
        // Sin ninguna alarma propia (recién restaurado, iCloud aún bajando), que
        // falte una marcada no quiere decir que se borrara.
        if existing.isEmpty {
            merge.keep.formUnion(document.intersection(marked))
        }
        return merge
    }

    /// Si el share quedó distinto de lo que este dispositivo pondría: se creó con
    /// una versión anterior, la alarma se borró desde otro lado o una subida falló.
    static func needsPush(document: Set<UUID>?, local: Set<UUID>, keep: Set<UUID>) -> Bool {
        guard let document else { return !local.isEmpty }
        return document != local.union(keep)
    }

    // MARK: - Invitado

    /// Qué hace un invitado con las alarmas para todos que trae la cuenta.
    struct GuestPlan: Equatable, Sendable {
        /// Se crean o se ponen al día, en el orden del share.
        var apply: [UUID] = []
        /// El dueño ya no las comparte: se van.
        var remove: Set<UUID> = []
        /// Siguen siendo del share (también las que esta persona quitó de su
        /// lista: su marca de borrado tiene que durar mientras estén ahí).
        var present: Set<UUID> = []
    }

    /// - Parameters:
    ///   - document: los ids del share; nil = no trae la lista (el dueño la editó
    ///     con una versión anterior): se queda todo como estaba.
    ///   - current: las copias que ya vinieron con esta cuenta.
    ///   - sharedOnTheirOwn: las que además le compartieron aparte; mandan esas.
    ///   - deletedByMe: las que esta persona quitó de su lista.
    static func guestPlan(document: [UUID]?, current: Set<UUID>, sharedOnTheirOwn: Set<UUID>, deletedByMe: Set<UUID>) -> GuestPlan {
        guard let document else { return GuestPlan(present: current) }
        var seen: Set<UUID> = []
        let ids = document.filter { seen.insert($0).inserted }.prefix(maxShared)
        return GuestPlan(
            apply: ids.filter { !sharedOnTheirOwn.contains($0) && !deletedByMe.contains($0) },
            remove: current.subtracting(ids).subtracting(sharedOnTheirOwn),
            present: Set(ids)
        )
    }
}
