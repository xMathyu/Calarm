//
//  AlarmScheduler.swift
//  Calarm
//

import ActivityKit
import AlarmKit
import AppIntents
import Foundation
import SwiftUI

// `CalarmAlarmMetadata` lives in its own file (Models/CalarmAlarmMetadata.swift)
// so it can be shared, as the SAME type, with the widget extension that renders
// the AlarmKit Live Activity (countdown). ActivityKit matches activities by the
// attributes type, so the struct must compile into both targets.

extension CalarmAlarmMetadata {
    /// App-side convenience. Kept out of the shared file so the widget target
    /// doesn't have to depend on `ReminderCategory`.
    var category: ReminderCategory? {
        ReminderCategory(rawValue: categoryRaw)
    }
}

extension LocalizedStringResource {
    /// Texto que sale de los datos de la persona (el nombre de su alarma), no del
    /// catálogo de la app: viaja como ARGUMENTO de un formato `%@` en vez de como
    /// clave de localización.
    ///
    /// `LocalizedStringResource(stringLiteral:)` toma la cadena como clave, y
    /// AlarmKit la resuelve tarde — cuando la alarma suena, en otro proceso y con
    /// el locale del sistema. Una alarma llamada "Recordatorio" o "Detener"
    /// (claves que sí existen en `Localizable.xcstrings`) se mostraría traducida,
    /// y un título con "%" pasaría por el formateador. Interpolando, el texto va
    /// como dato dentro del propio recurso y sale tal cual se escribió.
    static func verbatim(_ text: String) -> LocalizedStringResource {
        LocalizedStringResource("\(text)")
    }
}

/// Low-level wrapper over `AlarmManager.shared`. Schedules and cancels individual alarms.
final class AlarmScheduler {
    private let manager: AlarmManager
    private let store: AlarmStore
    /// Errores de AlarmKit ya anotados en Diagnóstico en este arranque. El sync
    /// corre muchas veces, una alarma son hasta 32 horas y el registro guarda
    /// 120 líneas: sin permiso, una línea por alarma y hora lo llenaba en un
    /// solo pase (visto en el simulador). Cada error distinto se anota una vez.
    private var reportedFailures: Set<String> = []

    init(manager: AlarmManager = .shared, store: AlarmStore) {
        self.manager = manager
        self.store = store
    }

    var authorizationState: AlarmManager.AuthorizationState {
        manager.authorizationState
    }

    func isAuthorized() async -> Bool {
        manager.authorizationState == .authorized
    }

    func requestAuthorization() async throws -> Bool {
        let state = try await manager.requestAuthorization()
        return state == .authorized
    }

    /// Schedules a single alarm at `fireDate` and tracks it under `ownerID`.
    ///
    /// An alarm already scheduled for that instant is reused only while its
    /// CONTENT still matches: AlarmKit hands the presentation to the system at
    /// schedule time and there's no way to edit it afterwards, so renaming an
    /// alarm (or changing its icon, its tone, its snooze) has to cancel and
    /// re-schedule. Without this a rename only took effect on occurrences that
    /// hadn't been programmed yet — the next few kept ringing with the old title.
    @discardableResult
    func schedule(
        ownerID: String,
        fireDate: Date,
        title: String,
        symbolName: String,
        category: ReminderCategory,
        snooze: SnoozeInterval,
        tone: AlarmTone,
        countdown: AlarmCountdown = .off,
        meetingURL: URL? = nil,
        location: String? = nil,
        challenge: WakeChallenge? = nil
    ) async throws -> UUID {
        #if DEBUG
        // Las capturas de la tienda (`-demoScreen`) no programan nada: la primera
        // llamada a AlarmKit saca el permiso del sistema, que tapa la pantalla, y en
        // Xcode 27 no se puede aceptar sin tocar el simulador a mano.
        if DemoData.requestedScreen != nil { return UUID() }
        #endif
        // Una misma hora de la misma alarma, una sola vez a la vez. Al arrancar
        // corren varios syncs en paralelo y, mientras uno esperaba a AlarmKit,
        // el otro no encontraba la entrada en el store y programaba otra: tras
        // reprogramar 152 alarmas perdidas, AlarmKit tenía 433 (simulador,
        // 2026-11-21). Las sobrantes solo se limpiaban en el siguiente arranque
        // en frío y, mientras tanto, la alarma sonaba dos o tres veces.
        let key = "\(ownerID)|\(Int(fireDate.timeIntervalSince1970.rounded()))"
        if let running = pendingSchedules[key] {
            return try await running.value
        }
        let task = Task {
            try await performSchedule(
                ownerID: ownerID,
                fireDate: fireDate,
                title: title,
                symbolName: symbolName,
                category: category,
                snooze: snooze,
                tone: tone,
                countdown: countdown,
                meetingURL: meetingURL,
                location: location,
                challenge: challenge
            )
        }
        pendingSchedules[key] = task
        defer { pendingSchedules[key] = nil }
        return try await task.value
    }

    /// Lo que se está programando ahora mismo, por alarma y hora (ver `schedule`).
    private var pendingSchedules: [String: Task<UUID, any Error>] = [:]

    private func performSchedule(
        ownerID: String,
        fireDate: Date,
        title: String,
        symbolName: String,
        category: ReminderCategory,
        snooze: SnoozeInterval,
        tone: AlarmTone,
        countdown: AlarmCountdown,
        meetingURL: URL?,
        location: String?,
        challenge: WakeChallenge?
    ) async throws -> UUID {
        let fingerprint = Self.contentHash(
            title: title,
            symbolName: symbolName,
            category: category,
            snooze: snooze,
            tone: tone,
            countdown: countdown,
            meetingURL: meetingURL,
            location: location,
            challenge: challenge
        )

        if let existing = store.entry(forOwner: ownerID, fireDate: fireDate) {
            if existing.contentHash == fingerprint { return existing.alarmID }
            // An alarm that is ringing right now (or counting down after a snooze)
            // is left alone — cancelling it would kill the alert in progress. The
            // next sync, once it's finished, picks up the new content.
            if activeAlarmIDs().contains(existing.alarmID) { return existing.alarmID }
            try? await manager.cancel(id: existing.alarmID)
            store.remove(ownerID: ownerID, fireDate: fireDate)
        }

        let alarmID = UUID()
        let configuration = makeConfiguration(
            title: title,
            symbolName: symbolName,
            category: category,
            fireDate: fireDate,
            snooze: snooze,
            tone: tone,
            countdown: countdown,
            ownerID: ownerID,
            meetingURL: meetingURL,
            location: location,
            challenge: challenge,
            alarmID: alarmID
        )
        // Mientras AlarmKit la programa, el store todavía no la conoce: que
        // `reconcileWithSystem` no la tome por huérfana (ver `inFlight`).
        inFlight.insert(alarmID)
        defer { inFlight.remove(alarmID) }
        do {
            _ = try await manager.schedule(id: alarmID, configuration: configuration)
        } catch {
            // Una alarma que AlarmKit no acepta no suena. Antes el error solo
            // quedaba en un `lastError` que no se muestra en ningún sitio.
            if reportedFailures.insert("\(error)").inserted {
                let when = fireDate.formatted(date: .abbreviated, time: .shortened)
                ShareDiagnostics.log("❌ AlarmKit no programó '\(title)' (\(when)), ni otras con el mismo error: \(error)")
            }
            throw error
        }
        store.store(alarmID: alarmID, forOwner: ownerID, fireDate: fireDate, contentHash: fingerprint)
        scheduledThisRun[alarmID] = Date()
        return alarmID
    }

    /// Cuándo se programó, en este arranque, cada alarma (para el diagnóstico de
    /// `forgetLostAlarms`).
    private var scheduledThisRun: [UUID: Date] = [:]

    /// Alarmas que AlarmKit ya puede tener pero que el store aún no apuntó,
    /// porque `schedule` sigue esperando la respuesta.
    ///
    /// Al arrancar corren a la vez varios syncs (el `.task`, el de `.active`,
    /// el del calendario, el de tras escanear lo compartido), y
    /// `reconcileWithSystem` cancelaba como desconocida una alarma recién
    /// aceptada por AlarmKit cuya respuesta aún no había llegado. Luego el
    /// store la apuntaba como programada sin que existiera, y no sonaba nunca.
    /// Visto en el simulador el 2026-11-21 («programada hace 0 s»); es la
    /// explicación más probable de la alarma compartida que no sonó ese día.
    private var inFlight: Set<UUID> = []

    /// Olvida las entradas del store cuya alarma ya no está en AlarmKit, para que
    /// el próximo `schedule` de esa hora la programe de nuevo.
    ///
    /// `schedule` se fía del store: si ya hay una entrada para esa hora con el
    /// mismo contenido, no llama a AlarmKit. Si el sistema pierde la alarma por
    /// su cuenta, el store sigue diciendo que está programada, nada la vuelve a
    /// programar y no suena. Pasó el 2026-11-21 con una alarma compartida: el
    /// log del iPhone mostraba que AlarmKit no tenía nada antes del día 27, y a
    /// las 18:29 la app intentó cancelar la alarma de las 16:30 y AlarmKit
    /// respondió «Alarm does not exist».
    ///
    /// Solo cuenta lo que todavía no tenía que sonar: una alarma que ya sonó sale
    /// de AlarmKit, y esa entrada la limpia `cancelOrphans` como siempre.
    @discardableResult
    func forgetLostAlarms(now: Date = Date()) -> Int {
        // Sin la lista del sistema no se puede saber qué falta, así que no se toca nada.
        guard let systemAlarms = try? manager.alarms else { return 0 }
        let scheduledIDs = Set(systemAlarms.map(\.id))
        let lost = store.allEntries().filter { $0.fireDate > now && !scheduledIDs.contains($0.alarmID) }
        guard !lost.isEmpty else { return 0 }
        store.remove(lost.map { ($0.ownerID, $0.fireDate) })
        let detail = lost.prefix(3).map { entry in
            let when = entry.fireDate.formatted(date: .abbreviated, time: .shortened)
            let age = scheduledThisRun[entry.alarmID].map { "programada hace \(Int(now.timeIntervalSince($0))) s" } ?? "de antes"
            return "\(entry.ownerID.prefix(14))… \(when), \(age)"
        }.joined(separator: "; ")
        ShareDiagnostics.log("⚠️ AlarmKit había perdido \(lost.count) alarma(s) de \(systemAlarms.count) (\(detail)): se vuelven a programar")
        return lost.count
    }

    #if DEBUG
    /// Lo que AlarmKit tiene programado de esta app, para comprobar arreglos.
    var systemAlarmCount: Int { (try? manager.alarms.count) ?? -1 }

    /// Simula que el sistema perdió las alarmas: las cancela en AlarmKit sin
    /// tocar el store (`-demoLoseAlarms`).
    func dropSystemAlarmsKeepingStore() {
        for alarm in (try? manager.alarms) ?? [] {
            try? manager.cancel(id: alarm.id)
        }
    }
    #endif

    /// Everything the person sees or hears when the alarm fires, in one string.
    /// A `nil` stored hash (an entry written by a build that predates this) never
    /// matches, so those alarms get reprogrammed once and then settle.
    private static func contentHash(
        title: String,
        symbolName: String,
        category: ReminderCategory,
        snooze: SnoozeInterval,
        tone: AlarmTone,
        countdown: AlarmCountdown,
        meetingURL: URL?,
        location: String?,
        challenge: WakeChallenge?
    ) -> String {
        [
            title,
            symbolName,
            String(category.rawValue),
            String(snooze.rawValue),
            tone.rawValue,
            String(countdown.rawValue),
            meetingURL?.absoluteString ?? "",
            location ?? "",
            challenge?.fingerprint ?? "",
        ].joined(separator: "\u{1F}")
    }

    /// Cuándo hay que entregarle la alarma al sistema para que la cuenta regresiva
    /// termine justo a la hora de sonar, o `nil` si no lleva cuenta.
    ///
    /// La cuenta corre ENTRE la fecha programada y la alerta: medido en un
    /// iPhone 17 con iOS 26 (2026-09-21), una alarma con `schedule` en T y
    /// `preAlert` de C entra en cuenta en T y suena en T + C. Por eso se entrega
    /// C antes de la hora que la persona puso.
    ///
    /// Si esa fecha adelantada ya pasó —la alarma es dentro de 5 minutos y la
    /// cuenta dura 10— no hay hueco: devuelve `nil` y la alarma se programa a
    /// secas. Sonar a su hora importa más que la animación.
    static func countdownStart(
        fireDate: Date,
        countdown: AlarmCountdown,
        now: Date = Date()
    ) -> Date? {
        guard let seconds = countdown.seconds else { return nil }
        let start = fireDate.addingTimeInterval(-seconds)
        return start > now ? start : nil
    }

    /// Cancels every alarm scheduled for the given owner.
    func cancelAll(ownerID: String) async {
        for entry in store.allEntries(forOwner: ownerID) {
            try? await manager.cancel(id: entry.alarmID)
        }
        store.removeAll(forOwner: ownerID)
    }

    /// Cancels alarms for the owner whose fireDate is NOT in `validFireDates`.
    ///
    /// Alarms the system currently has ALERTING or in a snooze COUNTDOWN are left
    /// alone: their original fireDate is already in the past, so they never appear
    /// in `keepFireDates`, but cancelling them would kill the countdown Live
    /// Activity and silently drop the re-ring (this ran on every app foreground, so
    /// merely tapping the Live Activity used to cancel the snoozed alarm). Their
    /// store entries get cleaned up by a later sync, once the alarm has finished
    /// and left the system's list.
    func cancelOrphans(ownerID: String, keepFireDates: Set<Date>) async {
        let keepTimestamps = keepFireDates.map { $0.timeIntervalSince1970 }
        let activeIDs = activeAlarmIDs()
        for entry in store.allEntries(forOwner: ownerID) {
            if activeIDs.contains(entry.alarmID) { continue }
            let matches = keepTimestamps.contains { abs($0 - entry.fireDate.timeIntervalSince1970) < 1 }
            if !matches {
                try? await manager.cancel(id: entry.alarmID)
                store.remove(ownerID: ownerID, fireDate: entry.fireDate)
            }
        }
    }

    /// Returns all stored entries whose ownerID starts with the calendar prefix.
    func storedEntriesOwnedByCalendar() async -> [(ownerID: String, alarmID: UUID, fireDate: Date)] {
        store.allEntries().filter { $0.ownerID.hasPrefix(SyncCoordinator.ownerIDPrefix) }
    }

    /// Reconciles the system's scheduled alarms against the store and the app's data.
    ///
    /// Two kinds of orphans are removed:
    /// 1. Store entries whose owner no longer exists (`isValidOwner` returns false) —
    ///    e.g. the reminder was deleted but a cancellation failed silently.
    /// 2. System alarms the store doesn't know about — e.g. scheduled by an old app
    ///    version with a pre-v2 store format. Without this they ring forever because
    ///    no normal flow can ever reach them.
    func reconcileWithSystem(isValidOwner: (String) -> Bool) async {
        for entry in store.allEntries() where !isValidOwner(entry.ownerID) {
            try? manager.cancel(id: entry.alarmID)
            store.remove(ownerID: entry.ownerID, fireDate: entry.fireDate)
        }

        guard let systemAlarms = try? manager.alarms else { return }
        // Las que se están programando ahora mismo aún no están en el store.
        let knownIDs = Set(store.allEntries().map(\.alarmID)).union(inFlight)
        var cancelled = 0
        for alarm in systemAlarms where !knownIDs.contains(alarm.id) {
            try? manager.cancel(id: alarm.id)
            cancelled += 1
        }
        if cancelled > 0 {
            ShareDiagnostics.log("🧹 \(cancelled) alarma(s) de AlarmKit que la app ya no conocía, canceladas")
        }
    }

    /// Cancels every alarm tracked in the store.
    func cancelAllStored() async {
        for entry in store.allEntries() {
            try? await manager.cancel(id: entry.alarmID)
        }
        store.clearAll()
    }

    // MARK: - Retos

    /// La alarma de Calarm dueña de un id de AlarmKit, y la hora para la que se
    /// programó.
    func owner(forAlarmID alarmID: UUID) -> (ownerID: String, fireDate: Date)? {
        store.owner(ofAlarmID: alarmID)
    }

    func storedFireDates(ownerID: String) -> [Date] {
        store.allEntries(forOwner: ownerID).map(\.fireDate)
    }

    /// Las alarmas que están sonando ahora mismo.
    func alertingAlarmIDs() -> Set<UUID> {
        guard let alarms = try? manager.alarms else { return [] }
        return Set(alarms.filter { $0.state == .alerting }.map(\.id))
    }

    func stop(alarmID: UUID) {
        try? manager.stop(id: alarmID)
    }

    /// Posponer: la alarma pasa a cuenta regresiva (`postAlert`) y vuelve a sonar.
    func snooze(alarmID: UUID) {
        try? manager.countdown(id: alarmID)
    }

    /// Detiene las alarmas del dueño que estén sonando o en cuenta regresiva,
    /// salvo `keep`.
    func stopActive(ownerID: String, except keep: UUID? = nil) {
        let active = activeAlarmIDs()
        for entry in store.allEntries(forOwner: ownerID)
        where active.contains(entry.alarmID) && entry.alarmID != keep {
            try? manager.stop(id: entry.alarmID)
        }
    }

    // MARK: - Varios avisos de una misma alarma

    /// Hook de «Posponer».
    ///
    /// Una alarma con varios avisos (20 min antes, 10 antes y a la hora) son
    /// varias alarmas de AlarmKit, cada una con su propio posponer, y los
    /// pospuestos se apilaban: el aviso de las 9:40 pospuesto 10 minutos volvía
    /// a sonar a las 9:50 junto con el aviso de las 9:50, a las 10:00 sonaban
    /// tres a la vez, y había que detenerlas una por una (2026-11-21).
    ///
    /// Al posponer, lo que siga sonando o pospuesto de esa misma alarma se calla:
    /// queda un solo pospuesto, el de ahora.
    ///
    /// Ese pospuesto NO se quita nunca, aunque otro aviso de la alarma vaya a
    /// sonar antes de que acabe. Hasta 1.1.1 ese aviso «hacía de posponer» y el
    /// pospuesto se detenía en el acto. Reportado el 2026-12-02: un despertador
    /// con avisos a las 06:40 y a las 06:50, pospuesto a las 06:40 (el log decía
    /// «el aviso de las 06:50 hace de posponer»), y no volvió a sonar nada. Si
    /// ese aviso no suena, por lo que sea, la persona se queda sin despertador.
    ///
    /// Los dos pueden llegar a la vez, y no pasa nada: el primer toque (Detener
    /// o Posponer) calla al otro. Con un posponer de 10 minutos y un aviso 10
    /// minutos después, el aviso suena unos segundos antes que el pospuesto, y
    /// al tocarlo el pospuesto se calla antes de volver a sonar. Así el
    /// pospuesto solo se oye si el aviso falla.
    func userSnoozed(alarmID: UUID, now: Date = Date()) {
        guard let owner = store.owner(ofAlarmID: alarmID),
              let systemAlarms = try? manager.alarms
        else { return }
        stopRingingOrSnoozed(
            entriesOfSameAlarm(as: owner.ownerID),
            systemAlarms: systemAlarms,
            except: alarmID,
            now: now
        )
        // Rastro en Diagnóstico de cada posponer: sin él no se puede saber, ante
        // un «no volvió a sonar», si la alarma quedó de verdad en cuenta regresiva.
        let aviso = owner.fireDate.formatted(date: .omitted, time: .shortened)
        let snoozed = systemAlarms.first { $0.id == alarmID }
        if let snoozed, snoozed.state == .countdown, let seconds = snoozed.countdownDuration?.postAlert {
            let when = now.addingTimeInterval(seconds).formatted(date: .omitted, time: .shortened)
            ShareDiagnostics.log("💤 Posponer el aviso de las \(aviso): vuelve a sonar a las \(when)")
        } else {
            let state = snoozed.map { "\($0.state)" } ?? "ya no está en AlarmKit"
            ShareDiagnostics.log("⚠️ Posponer el aviso de las \(aviso): no quedó en cuenta regresiva (\(state))")
        }
    }

    /// Hook de «Detener»: lo demás de la misma alarma que esté sonando o
    /// pospuesto se calla también. Antes detener una dejaba sonando las otras.
    ///
    /// «La misma alarma» incluye los refuerzos de su reto, que van con otro
    /// dueño. Una alerta de AlarmKit no se apaga sola, así que con el teléfono
    /// lejos la alarma y sus refuerzos de los 2, 5 y 10 minutos acaban sonando
    /// todos a la vez. Hasta 1.1.2 «Detener» en una dejaba sonando las del otro
    /// dueño. Lo reportó un amigo el 2026-12-11: «Detener» en el aviso de las
    /// 4:25 a las 4:51, y un minuto después aún quedaban 2 sonando. Lo que no
    /// se resolvió vuelve a sonar al minuto igual (`insistAfterStop`), una
    /// sola vez y no amontonado.
    func userStopped(alarmID: UUID, now: Date = Date()) {
        guard let owner = store.owner(ofAlarmID: alarmID),
              let systemAlarms = try? manager.alarms
        else { return }
        ShareDiagnostics.log("⏹️ Detener el aviso de las \(owner.fireDate.formatted(date: .omitted, time: .shortened))")
        stopRingingOrSnoozed(
            entriesOfSameAlarm(as: owner.ownerID),
            systemAlarms: systemAlarms,
            except: alarmID,
            now: now
        )
    }

    /// Los dueños que forman una misma alarma de Calarm: la principal y los
    /// refuerzos de su reto (ver `ReminderScheduler.backupOwnerID`). Un dueño
    /// del calendario va solo.
    static func ownerIDsOfSameAlarm(as ownerID: String) -> [String] {
        guard let reminderID = ReminderScheduler.reminderID(fromOwnerID: ownerID) else { return [ownerID] }
        return [
            ReminderScheduler.ownerID(forReminderID: reminderID),
            ReminderScheduler.backupOwnerID(forReminderID: reminderID),
        ]
    }

    private func entriesOfSameAlarm(as ownerID: String) -> [(alarmID: UUID, fireDate: Date)] {
        Self.ownerIDsOfSameAlarm(as: ownerID).flatMap { store.allEntries(forOwner: $0) }
    }

    private func stopRingingOrSnoozed(
        _ entries: [(alarmID: UUID, fireDate: Date)],
        systemAlarms: [Alarm],
        except keep: UUID,
        now: Date
    ) {
        let states = Dictionary(systemAlarms.map { ($0.id, $0.state) }, uniquingKeysWith: { first, _ in first })
        let toStop = Self.ringingOrSnoozed(entries, states: states, except: keep, now: now)
        for id in toStop {
            try? manager.stop(id: id)
        }
        if !toStop.isEmpty {
            ShareDiagnostics.log("🔕 Se callan \(toStop.count) aviso(s) repetidos de la misma alarma")
        }
    }

    /// Las alarmas de `entries` que están sonando o pospuestas, salvo `keep`.
    ///
    /// Una en cuenta regresiva cuya hora todavía no llegó NO es un posponer: es
    /// la cuenta previa (Ajustes › Cuenta regresiva) de un aviso que aún no ha
    /// sonado, y se deja. `stopActive` no hace esa distinción.
    static func ringingOrSnoozed(
        _ entries: [(alarmID: UUID, fireDate: Date)],
        states: [UUID: Alarm.State],
        except keep: UUID,
        now: Date
    ) -> [UUID] {
        entries.compactMap { entry in
            guard entry.alarmID != keep, let state = states[entry.alarmID] else { return nil }
            if state == .alerting { return entry.alarmID }
            if state == .scheduled { return nil }
            return entry.fireDate <= now ? entry.alarmID : nil
        }
    }

    // MARK: - Private

    /// IDs of alarms in a non-`.scheduled` state: alerting right now, or counting
    /// down / paused after a snooze.
    private func activeAlarmIDs() -> Set<UUID> {
        guard let alarms = try? manager.alarms else { return [] }
        return Set(alarms.filter { $0.state != .scheduled }.map(\.id))
    }

    private func makeConfiguration(
        title: String,
        symbolName: String,
        category: ReminderCategory,
        fireDate: Date,
        snooze: SnoozeInterval,
        tone: AlarmTone,
        countdown: AlarmCountdown,
        ownerID: String,
        meetingURL: URL?,
        location: String?,
        challenge: WakeChallenge?,
        alarmID: UUID
    ) -> AlarmManager.AlarmConfiguration<CalarmAlarmMetadata> {
        let hasLocation = (location?.isEmpty == false) && meetingURL == nil
        let hasChallenge = challenge?.isReady == true

        // Con reto, el botón secundario abre la app con el juego, y resolverlo es
        // lo único que apaga la alarma: el control de parar del sistema no se
        // puede quitar, pero detenerla sin resolver la hace volver a sonar.
        // Sin reto: when the event has a physical location, the secondary button
        // navigates to it (stopping the alarm). Otherwise we keep snooze.
        let secondaryButton: AlarmButton
        let secondaryBehavior: AlarmPresentation.Alert.SecondaryButtonBehavior
        let secondaryIntent: any LiveActivityIntent
        if hasChallenge {
            secondaryButton = AlarmButton(
                text: "Resolver reto",
                textColor: .white,
                systemImageName: "puzzlepiece.extension.fill"
            )
            secondaryBehavior = .custom
            secondaryIntent = SolveChallengeIntent(alarmID: alarmID.uuidString)
        } else if hasLocation, let location {
            secondaryButton = AlarmButton(
                text: "Ir",
                textColor: .white,
                systemImageName: "location.fill"
            )
            secondaryBehavior = .custom
            secondaryIntent = NavigateToEventIntent(alarmID: alarmID.uuidString, locationQuery: location)
        } else {
            secondaryButton = AlarmButton(
                text: "Posponer",
                textColor: .white,
                systemImageName: "zzz"
            )
            secondaryBehavior = .countdown
            secondaryIntent = SnoozeAlarmIntent(alarmID: alarmID.uuidString)
        }

        // The system alert only has room for a title — it shows it next to the app
        // name — so an empty one leaves just "Calarm" on the Lock Screen and on the
        // Apple Watch. Never hand AlarmKit a blank title.
        let safeTitle: String = {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? category.localizedTitle : trimmed
        }()

        // Append location to the title so the user sees where to go in the alert UI.
        let alertTitle: String = {
            guard hasLocation, let location else { return safeTitle }
            return "\(safeTitle) · \(location)"
        }()

        let alertContent = AlarmPresentation.Alert(
            title: .verbatim(alertTitle),
            stopButton: AlarmButton(
                text: "Detener",
                textColor: .white,
                systemImageName: "stop.fill"
            ),
            secondaryButton: secondaryButton,
            secondaryButtonBehavior: secondaryBehavior
        )

        let countdownContent = AlarmPresentation.Countdown(
            title: .verbatim(safeTitle),
            pauseButton: AlarmButton(
                text: "Pausar",
                textColor: .white,
                systemImageName: "pause.fill"
            )
        )

        let pausedContent = AlarmPresentation.Paused(
            title: "En pausa",
            resumeButton: AlarmButton(
                text: "Reanudar",
                textColor: .white,
                systemImageName: "play.fill"
            )
        )

        let presentation = AlarmPresentation(
            alert: alertContent,
            countdown: countdownContent,
            paused: pausedContent
        )

        let metadata = CalarmAlarmMetadata(
            ownerID: ownerID,
            title: safeTitle,
            symbolName: symbolName,
            categoryRaw: category.rawValue,
            teamsURLString: meetingURL?.absoluteString,
            location: location,
            hasChallenge: hasChallenge ? true : nil
        )

        let attributes = AlarmAttributes(
            presentation: presentation,
            metadata: metadata,
            tintColor: category.tint
        )

        let stopIntent = StopAlarmIntent(alarmID: alarmID.uuidString)

        let countdownStart = Self.countdownStart(fireDate: fireDate, countdown: countdown)

        return AlarmManager.AlarmConfiguration(
            countdownDuration: Alarm.CountdownDuration(
                preAlert: countdownStart == nil ? nil : countdown.seconds,
                postAlert: snooze.seconds
            ),
            schedule: .fixed(countdownStart ?? fireDate),
            attributes: attributes,
            stopIntent: stopIntent,
            secondaryIntent: secondaryIntent,
            sound: tone.alertSound
        )
    }
}
