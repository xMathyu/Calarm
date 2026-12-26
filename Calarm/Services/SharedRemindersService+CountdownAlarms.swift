//
//  SharedRemindersService+CountdownAlarms.swift
//  Calarm
//
//  Las alarmas «para todos» de una cuenta regresiva (las reglas, en
//  `CountdownAlarms`). No son shares aparte: viajan dentro del de la cuenta, en
//  `shares/{id}.countdown.alarms`. Quien acepta la cuenta acepta también sus
//  alarmas, y las que se agreguen después le llegan con el mismo push de «cambió».
//
//  En el teléfono del invitado cada una es una alarma recibida más (`Reminder`
//  con `isReceivedShare`), que recuerda por qué cuenta vino
//  (`FirestoreShareStore.Received.countdownID`): puede cambiar sus avisos,
//  apagarla o quitarla sin tocar la de los demás.
//
//  Solo por Firestore: los shares de CloudKit de antes de la 1.1 no las llevan
//  (sus invitados se pasan a Firestore solos, ver «Migración desde CloudKit»).
//

import Foundation
import SwiftData

extension SharedRemindersService {

    // MARK: - Dueño

    /// Las alarmas propias «para todos» de una cuenta, de la más antigua a la más
    /// nueva y sin pasar del tope.
    func alarmsForEveryone(of countdownID: UUID, reserving taken: Int = 0) -> [Reminder] {
        let ids = CountdownLinkStore.shared.everyoneIDs(for: countdownID)
        guard !ids.isEmpty else { return [] }
        let sorted = ownReminders()
            .filter { ids.contains($0.id) }
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
        return Array(sorted.prefix(max(0, CountdownAlarms.maxShared - taken)))
    }

    private func ownReminders() -> [Reminder] {
        let descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { !$0.isReceivedShare })
        return (try? modelContainer.mainContext.fetch(descriptor)) ?? []
    }

    func countdownAlarmMaps(for reminders: [Reminder]) -> [FirestoreMapping.Map] {
        reminders.map { reminder in
            let style = CategoryStore.shared?.style(for: reminder) ?? CategoryStyle(builtin: reminder.category)
            return FirestoreMapping.countdownAlarmMap(
                from: makePayload(from: reminder),
                categorySymbol: style.iconKind == .symbol ? style.iconValue : reminder.category.defaultSymbol
            )
        }
    }

    /// Antes de reescribir el share de una cuenta: junta sus alarmas para todos
    /// con las que ya trae el documento (`existing`), que pudo poner otro
    /// dispositivo de la misma persona. Devuelve el contenido con la lista final,
    /// las que este dispositivo da por vistas (`FirestoreShareStore.Owned.alarmIDs`)
    /// y si la lista del documento quedó distinta aunque aquí no cambiara nada (la
    /// reescribió otro dispositivo con una versión que no la conoce).
    func mergingCountdownAlarms(
        _ content: FirestoreShareContent,
        existing: [String: Any]?
    ) -> (content: FirestoreShareContent, alarmIDs: [String], listDiffers: Bool) {
        guard content.kind == .countdown else { return (content, [], false) }
        let inDocument = existing.flatMap { FirestoreMapping.countdownAlarmMaps(in: $0["countdown"]) }
        let merge = adoptCountdownAlarms(of: content.id, from: existing)
        let kept = (inDocument ?? []).filter { merge.keep.contains($0.id) }.map(\.map)
        let mine = alarmsForEveryone(of: content.id, reserving: kept.count)
        var content = content
        content.content["alarms"] = countdownAlarmMaps(for: mine) + kept
        let count = mine.count + kept.count
        if count > 0 {
            content.preview["alarmCount"] = count
        } else {
            content.preview.removeValue(forKey: "alarmCount")
        }
        content.updatedAt = mine.map(\.updatedAt).reduce(content.updatedAt, max)
        let listDiffers = CountdownAlarms.needsPush(
            document: inDocument.map { Set($0.map(\.id)) },
            local: Set(mine.map(\.id)),
            keep: merge.keep
        )
        return (content, mine.map(\.id.uuidString), listDiffers)
    }

    /// Pone al día las marcas «para todos» de este dispositivo con lo que otro
    /// dispositivo del dueño dejó en el share.
    @discardableResult
    private func adoptCountdownAlarms(of countdownID: UUID, from document: [String: Any]?) -> CountdownAlarms.OwnerMerge {
        let links = CountdownLinkStore.shared
        let known = Set((FirestoreShareStore.owned(countdownID)?.alarmIDs ?? []).compactMap(UUID.init(uuidString:)))
        let merge = CountdownAlarms.ownerMerge(
            document: document
                .flatMap { FirestoreMapping.countdownAlarmMaps(in: $0["countdown"]) }
                .map { Set($0.map(\.id)) },
            known: known,
            marked: links.everyoneIDs(for: countdownID),
            existing: Set(ownReminders().map(\.id))
        )
        for id in merge.adopt {
            links.link(id, to: countdownID)
            links.setForEveryone(true, reminderID: id)
        }
        for id in merge.release {
            links.setForEveryone(false, reminderID: id)
        }
        if !merge.adopt.isEmpty || !merge.release.isEmpty, var entry = FirestoreShareStore.owned(countdownID) {
            entry.alarmIDs = known.union(merge.adopt).subtracting(merge.release).map(\.uuidString).sorted()
            FirestoreShareStore.setOwned(entry, for: countdownID)
        }
        return merge
    }

    /// En cada lectura de los shares propios: aprende las alarmas para todos que
    /// puso otro dispositivo y dice si hay que volver a subir la cuenta porque una
    /// cambió, se borró desde otro lado o no llegó a subir.
    func countdownAlarmsNeedPush(_ countdownID: UUID, document: [String: Any], lastPushed: Date) -> Bool {
        let merge = adoptCountdownAlarms(of: countdownID, from: document)
        let mine = alarmsForEveryone(of: countdownID, reserving: merge.keep.count)
        if mine.contains(where: { $0.updatedAt > lastPushed.addingTimeInterval(1) }) { return true }
        return CountdownAlarms.needsPush(
            document: FirestoreMapping.countdownAlarmMaps(in: document["countdown"]).map { Set($0.map(\.id)) },
            local: Set(mine.map(\.id)),
            keep: merge.keep
        )
    }

    /// Una alarma propia cambió, se borró o cambió de «para quién»: si es (o era)
    /// para todos, la cuenta se vuelve a subir con la lista nueva.
    func pushCountdown(ofAlarm reminderID: UUID, deleted: Bool = false) async {
        let links = CountdownLinkStore.shared
        let countdownID = links.countdownID(for: reminderID)
        let wasForEveryone = links.isForEveryone(reminderID)
        if deleted { links.forgetReminder(reminderID) }
        guard let countdownID, let entry = FirestoreShareStore.owned(countdownID),
              wasForEveryone || entry.alarmIDs?.contains(reminderID.uuidString) == true
        else { return }
        let descriptor = FetchDescriptor<CountdownEvent>(predicate: #Predicate { $0.id == countdownID && !$0.isReceivedShare })
        guard let event = try? modelContainer.mainContext.fetch(descriptor).first else { return }
        await pushFirestoreUpdate(countdown: event)
    }

    /// La alarma a la hora de una cuenta creada en otro dispositivo de esta
    /// persona llega por iCloud sin su unión: se une aquí por su id.
    func linkTimeAlarms(in context: ModelContext) {
        let links = CountdownLinkStore.shared
        let descriptor = FetchDescriptor<CountdownEvent>(predicate: #Predicate { $0.includesTime && !$0.isReceivedShare })
        guard let events = try? context.fetch(descriptor), !events.isEmpty else { return }
        let unlinked = events.filter { links.countdownID(for: CountdownAlarms.timeAlarmID(for: $0.id)) == nil }
        guard !unlinked.isEmpty else { return }
        let own = Set(ownReminders().map(\.id))
        for event in unlinked {
            let id = CountdownAlarms.timeAlarmID(for: event.id)
            guard own.contains(id) else { continue }
            links.link(id, to: event.id)
            links.setForEveryone(true, reminderID: id)
        }
    }

    // MARK: - Invitado

    /// Lo que cambió en las alarmas para todos de una cuenta recibida.
    struct AppliedCountdownAlarms {
        /// Las que siguen en el share (para no darlas por borradas).
        var present: Set<UUID> = []
        /// Nuevas en este teléfono.
        var added: [Reminder] = []
        /// A las que el dueño les cambió el horario.
        var rescheduled: [Reminder] = []
        /// Las que el dueño quitó y todavía iban a sonar.
        var removed: [ShareChangeNotifier.Alarm] = []
    }

    /// Crea, pone al día o quita en este teléfono las alarmas para todos que trae
    /// una cuenta recibida, y las programa. Quien llama guarda.
    ///
    /// `sharedOnTheirOwn`: las que además le compartieron aparte, si se sabe (una
    /// lectura completa); si no, lo que recuerda este dispositivo.
    func applyCountdownAlarms(
        in countdown: Any?,
        of countdownID: UUID,
        ownerName: String?,
        updatedAt: Date?,
        sharedOnTheirOwn: Set<UUID>?,
        in context: ModelContext
    ) async -> AppliedCountdownAlarms {
        let maps = FirestoreMapping.countdownAlarmMaps(in: countdown)
        let current = FirestoreShareStore.alarmIDs(ofCountdown: countdownID)
        let ids = maps?.map(\.id)
        let onTheirOwn = sharedOnTheirOwn ?? Set((ids ?? []).filter {
            guard let known = FirestoreShareStore.received($0) else { return false }
            return known.countdownID == nil
        })
        let plan = CountdownAlarms.guestPlan(
            document: ids,
            current: current,
            sharedOnTheirOwn: onTheirOwn,
            deletedByMe: Set((ids ?? []).filter(DeletedSharesStore.contains))
        )
        var result = AppliedCountdownAlarms(present: plan.present)

        for id in plan.apply {
            guard let map = maps?.first(where: { $0.id == id })?.map,
                  let payload = FirestoreMapping.payload(fromAlarm: map, id: id.uuidString, updatedAt: updatedAt)
            else { continue }
            let isNew = ((try? context.fetchCount(FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == id }))) ?? 0) == 0
            guard let applied = applyReceivedPayload(payload, localID: id, in: context) else { continue }
            // Apagada por esta persona: sigue apagada aunque el dueño la cambie.
            if MutedCountdownAlarmsStore.contains(id) { applied.reminder.isEnabled = false }
            FirestoreShareStore.setReceived(
                .init(
                    docID: id.uuidString,
                    kind: ShareKind.alarm.rawValue,
                    ownerName: ownerName,
                    photoRevision: 0,
                    countdownID: countdownID.uuidString
                ),
                for: id
            )
            if let ownerName {
                ownerNames[id] = SharedByPerson(name: ownerName, email: nil, phone: nil)
            }
            // Sale en el detalle de la cuenta, junto a las que ponga esta persona.
            CountdownLinkStore.shared.link(id, to: countdownID)
            if isNew {
                result.added.append(applied.reminder)
            } else if applied.scheduleChanged {
                result.rescheduled.append(applied.reminder)
            }
        }
        result.removed = await removeCountdownAlarms(plan.remove, in: context)
        // Con la app en pantalla los cambios llegan por la escucha, que no
        // reprograma: lo nuevo y lo movido se programan ya.
        for reminder in result.added + result.rescheduled {
            await reminderScheduler.syncAlarms(for: reminder)
        }
        return result
    }

    /// Quita de este teléfono copias que vinieron con una cuenta. Devuelve las que
    /// todavía iban a sonar, para avisar si la quitó el dueño.
    @discardableResult
    private func removeCountdownAlarms(_ ids: Set<UUID>, in context: ModelContext) async -> [ShareChangeNotifier.Alarm] {
        guard !ids.isEmpty else { return [] }
        var upcoming: [ShareChangeNotifier.Alarm] = []
        for id in ids {
            let descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == id && $0.isReceivedShare })
            for (index, reminder) in ((try? context.fetch(descriptor)) ?? []).enumerated() {
                if index == 0, ShareChangeNotifier.isUpcoming(reminder) {
                    upcoming.append(ShareChangeNotifier.Alarm(reminder))
                }
                context.delete(reminder)
            }
            await reminderScheduler.cancelAlarms(forReminderID: id)
            forgetCountdownAlarm(id)
        }
        return upcoming
    }

    /// Lo que este dispositivo recuerda de una alarma que vino con una cuenta.
    func forgetCountdownAlarm(_ id: UUID) {
        FirestoreShareStore.setReceived(nil, for: id)
        CountdownLinkStore.shared.forgetReminder(id)
        MutedCountdownAlarmsStore.set(false, for: id)
        ShareLeadTimesStore.forget(id)
        ownerNames[id] = nil
    }

    /// Los avisos de lo que cambió el dueño. En una cuenta recién aceptada las
    /// alarmas vienen con ella: no se avisa de cada una.
    func notifyCountdownAlarms(_ changes: AppliedCountdownAlarms, countdownTitle: String, ownerName: String?, isNewCountdown: Bool) async {
        if !isNewCountdown {
            for reminder in changes.added where reminder.isEnabled {
                await ShareChangeNotifier.notifyAdded(reminder, countdownTitle: countdownTitle, ownerName: ownerName)
            }
        }
        for reminder in changes.rescheduled where reminder.isEnabled {
            await ShareChangeNotifier.notifyScheduleChanged(reminder, ownerName: ownerName)
        }
        for alarm in changes.removed {
            await ShareChangeNotifier.notifyRemoved(alarm, countdownTitle: countdownTitle, ownerName: ownerName)
        }
    }

    /// La persona quitó de su lista una cuenta recibida: sus alarmas para todos se
    /// van con ella, sin aviso. Las que puso ella siguen sonando.
    func removeAlarms(ofReceivedCountdown countdownID: UUID) async {
        let context = modelContainer.mainContext
        let ids = FirestoreShareStore.alarmIDs(ofCountdown: countdownID)
        guard !ids.isEmpty else { return }
        await removeCountdownAlarms(ids, in: context)
        try? context.save()
        ShareDiagnostics.log("👋 \(ids.count) alarma(s) de una cuenta quitada")
    }
}

/// Las alarmas para todos que esta persona apagó en su teléfono. Cada lectura
/// rehace la copia con lo que dice el dueño, así que sin esto volvería a
/// encenderse sola. En iCloud, como `DeletedSharesStore`: vale para todos sus
/// dispositivos.
enum MutedCountdownAlarmsStore {
    private static let prefix = "mutedCountdownAlarm."

    private static var cloud: NSUbiquitousKeyValueStore { .default }

    static func contains(_ id: UUID) -> Bool {
        cloud.bool(forKey: prefix + id.uuidString)
    }

    static func set(_ muted: Bool, for id: UUID) {
        guard contains(id) != muted else { return }
        if muted {
            cloud.set(true, forKey: prefix + id.uuidString)
        } else {
            cloud.removeObject(forKey: prefix + id.uuidString)
        }
    }

    /// La persona encendió o apagó una alarma: solo se recuerda en las que
    /// vinieron con una cuenta regresiva.
    static func remember(isEnabled: Bool, for reminder: Reminder) {
        guard reminder.isReceivedShare, FirestoreShareStore.received(reminder.id)?.countdownID != nil else { return }
        set(!isEnabled, for: reminder.id)
    }
}
