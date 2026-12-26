//
//  CountdownTimeAlarm.swift
//  Calarm
//
//  La alarma «a la hora del evento» de una cuenta regresiva propia: la enciende
//  y apaga el editor de la cuenta («Alarma a esa hora»), y cuando el evento
//  cambia de fecha, de hora o de nombre, cambia con él. Nace «para todos»: si se
//  invita a alguien, también le suena (`CountdownAlarms`).
//
//  Aquí se guarda en SwiftData; programarla y contárselo a los demás lo hace
//  después `SharedRemindersService.countdownSaved`.
//

import Foundation
import SwiftData

@MainActor
enum CountdownTimeAlarm {
    /// La alarma propia de la cuenta que suena justo a la hora del evento, sea la
    /// que se creó sola u otra que la persona puso a esa misma hora.
    static func find(for countdownID: UUID, at time: CountdownAlarms.EventTime, now: Date = Date(), in context: ModelContext) -> Reminder? {
        let automaticID = CountdownAlarms.timeAlarmID(for: countdownID)
        let ids = CountdownLinkStore.shared.reminderIDs(for: countdownID).union([automaticID])
        let own = (try? context.fetch(FetchDescriptor<Reminder>(predicate: #Predicate { !$0.isReceivedShare }))) ?? []
        return own
            .filter { reminder in
                ids.contains(reminder.id) && CountdownAlarms.rings(
                    with: time,
                    alarmDate: reminder.date,
                    recurrence: reminder.recurrence,
                    hasOtherSchedules: !reminder.additionalSchedules.isEmpty,
                    now: now
                )
            }
            // Si hay varias, la que se creó sola.
            .min { ($0.id == automaticID ? 0 : 1, $0.createdAt) < ($1.id == automaticID ? 0 : 1, $1.createdAt) }
    }

    /// Si la cuenta tiene la alarma que se creó sola (se borra con ella).
    static func hasAutomatic(for countdownID: UUID, in context: ModelContext) -> Bool {
        let id = CountdownAlarms.timeAlarmID(for: countdownID)
        let descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == id && !$0.isReceivedShare })
        return ((try? context.fetchCount(descriptor)) ?? 0) > 0
    }

    /// Lo que se veía de la cuenta antes de editarla.
    struct Before {
        var time: CountdownAlarms.EventTime?
        var title: String
        var icon: Icon

        init(_ event: CountdownEvent) {
            time = event.alarmTime
            title = event.title
            icon = Icon(event)
        }
    }

    struct Icon: Equatable {
        var kind: ReminderIconKind
        var symbolName: String

        /// El emoji o símbolo de la cuenta. Su foto no pasa a la alarma: ahí es un
        /// círculo pequeño, y en la cuenta es el fondo.
        init(_ event: CountdownEvent) {
            switch event.iconKind {
            case .emoji where isEmojiIcon(event.iconValue):
                (kind, symbolName) = (.emoji, event.iconValue)
            case .symbol where !isEmojiIcon(event.iconValue):
                (kind, symbolName) = (.symbol, event.iconValue)
            default:
                (kind, symbolName) = (.symbol, ReminderCategory.event.defaultSymbol)
            }
        }
    }

    struct Change {
        /// La que se creó o se movió: hay que programarla.
        var saved: Reminder?
        /// La que se borró: hay que cancelarla.
        var deletedID: UUID?
    }

    /// Deja la alarma como pide el editor, después de guardar `event`. Quien llama
    /// guarda el contexto.
    ///
    /// - Parameters:
    ///   - before: la cuenta antes de editarla; nil si es nueva.
    ///   - wasOn: cómo estaba «Alarma a esa hora» al abrir el editor.
    ///   - isOn: cómo quedó.
    static func update(for event: CountdownEvent, before: Before?, wasOn: Bool, isOn: Bool, now: Date = Date(), in context: ModelContext) -> Change {
        let links = CountdownLinkStore.shared
        let automaticID = CountdownAlarms.timeAlarmID(for: event.id)
        let current = before?.time.flatMap { find(for: event.id, at: $0, now: now, in: context) }
        let time = event.alarmTime

        // La apagó, o el evento ya no tiene hora: entonces solo se va la que se
        // creó sola (otra que la persona puso a mano sigue siendo suya).
        if let current, (time != nil && wasOn && !isOn) || (time == nil && current.id == automaticID) {
            let id = current.id
            context.delete(current)
            links.forgetReminder(id)
            return Change(deletedID: id)
        }
        guard let time else { return Change() }

        if let current {
            let date = time.target(now: now)
            let recurrence = CountdownAlarms.recurrence(for: time)
            let icon = Icon(event)
            var changed = false
            if current.date != date || current.recurrence != recurrence, before?.time != time {
                current.date = date
                current.recurrence = recurrence
                changed = true
            }
            // El nombre y el ícono, solo si seguían siendo los de la cuenta.
            if let before, before.title != event.title, current.title == before.title {
                current.title = event.title
                changed = true
            }
            if let before, before.icon != icon, current.iconKind == before.icon.kind, current.symbolName == before.icon.symbolName {
                current.iconKind = icon.kind
                current.symbolName = icon.symbolName
                changed = true
            }
            if isOn, !wasOn, !current.isEnabled {
                current.isEnabled = true
                changed = true
            }
            guard changed else { return Change() }
            current.updatedAt = now
            return Change(saved: current)
        }

        // Si a esa hora ya le puso una a mano, esa misma vale.
        guard isOn, time.canRing(now: now), find(for: event.id, at: time, now: now, in: context) == nil else { return Change() }
        let taken = hasAutomatic(for: event.id, in: context)
        let icon = Icon(event)
        let alarm = Reminder(
            // Con ese id puede haber otra: la que se creó sola y la persona movió a
            // otra hora. Esa se queda, y esta es nueva.
            id: taken ? UUID() : automaticID,
            title: event.title,
            date: time.target(now: now),
            category: .event,
            iconKind: icon.kind,
            symbolName: icon.symbolName,
            recurrence: CountdownAlarms.recurrence(for: time)
        )
        context.insert(alarm)
        links.link(alarm.id, to: event.id)
        links.setForEveryone(true, reminderID: alarm.id)
        return Change(saved: alarm)
    }

    /// Una cuenta creada desde una alarma: quedan unidas y, si la alarma es la de
    /// la hora del evento, también es «para todos».
    static func link(seed reminderID: UUID, to event: CountdownEvent, in context: ModelContext) {
        let links = CountdownLinkStore.shared
        links.link(reminderID, to: event.id)
        guard let time = event.alarmTime,
              find(for: event.id, at: time, in: context)?.id == reminderID
        else { return }
        links.setForEveryone(true, reminderID: reminderID)
    }
}

extension CountdownEvent {
    /// Cuándo suena su alarma; nil si el evento no tiene hora.
    var alarmTime: CountdownAlarms.EventTime? {
        includesTime ? CountdownAlarms.EventTime(date: date, repeatsYearly: repeatsYearly) : nil
    }
}

extension SharedRemindersService {
    /// Después de guardar una cuenta en el editor: programa (o cancela) su alarma,
    /// y pone al día a los invitados de la cuenta y a las personas de confianza.
    func countdownSaved(_ event: CountdownEvent, alarm change: CountdownTimeAlarm.Change) async {
        if let id = change.deletedID {
            await reminderScheduler.cancelAlarms(forReminderID: id)
        }
        if let alarm = change.saved {
            await reminderScheduler.syncAlarms(for: alarm)
        }
        // La cuenta con su lista de alarmas ya cambiada: una sola subida.
        await pushUpdateIfShared(countdown: event)
        if let id = change.deletedID {
            NotificationCenter.default.post(name: .calarmReminderDeleted, object: id)
        }
        if let alarm = change.saved {
            // Por si esa misma alarma se compartió también aparte.
            await pushFirestoreUpdate(alarm)
            await writeCloudKitRecordIfShared(alarm)
            // Sin id: solo las personas de confianza (lo demás ya está).
            NotificationCenter.default.post(name: .calarmLocalRemindersChanged, object: nil)
        }
    }

    /// Se borró una cuenta propia: la alarma que se creó sola a su hora se va con
    /// ella. Las que puso la persona siguen sonando.
    func deleteTimeAlarm(ofCountdown countdownID: UUID) async {
        let id = CountdownAlarms.timeAlarmID(for: countdownID)
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == id && !$0.isReceivedShare })
        let alarms = (try? context.fetch(descriptor)) ?? []
        guard !alarms.isEmpty else { return }
        await reminderScheduler.cancelAlarms(forReminderID: id)
        for alarm in alarms { context.delete(alarm) }
        try? context.save()
        CountdownLinkStore.shared.forgetReminder(id)
        NotificationCenter.default.post(name: .calarmReminderDeleted, object: id)
    }
}
