//
//  AlarmEntity.swift
//  Calarm
//
//  Las alarmas de Calarmi como entidades de App Intents. Con esto Siri y Atajos
//  pueden nombrar una alarma concreta («desactiva Gimnasio en Calarmi»), y como
//  van al índice del sistema (`IndexedEntity`), Spotlight las muestra y Apple
//  Intelligence las encuentra cuando la persona habla de ellas.
//

import AppIntents
import CoreSpotlight
import Foundation
import SwiftData

nonisolated struct AlarmEntity: IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Alarma"
    static let defaultQuery = AlarmEntityQuery()

    let id: UUID
    let title: String
    /// Cuándo suena la próxima vez; `nil` si ya no va a sonar.
    let nextDate: Date?
    let isEnabled: Bool
    /// La línea gris («lun 22 dic, 7:00» o «Desactivada»), ya en el idioma de
    /// la app: se arma al crear la entidad porque aquí no hay actor principal.
    let subtitle: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(subtitle)",
            image: .init(systemName: isEnabled ? "alarm.fill" : "alarm")
        )
    }
}

extension AlarmEntity {
    @MainActor
    init(reminder: Reminder, now: Date = .now) {
        let next = Self.nextRing(of: reminder, after: now)
        let title = reminder.title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = reminder.id
        self.title = title.isEmpty ? appLocalized("Alarma") : title
        self.nextDate = reminder.isEnabled ? next : nil
        self.isEnabled = reminder.isEnabled
        if !reminder.isEnabled {
            self.subtitle = appLocalized("Desactivada")
        } else if let next {
            let formatter = DateFormatter()
            formatter.locale = LocalizationManager.shared.currentLocale
            formatter.setLocalizedDateFormatFromTemplate("EEEdMMMjmm")
            self.subtitle = formatter.string(from: next)
        } else {
            self.subtitle = appLocalized("Ya sonó")
        }
    }

    /// Todas las alarmas, las que van a sonar primero (por orden) y luego el resto.
    @MainActor
    static func all(now: Date = .now) -> [AlarmEntity] {
        let context = CalarmModelContainer.shared.mainContext
        let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
        return reminders
            .map { AlarmEntity(reminder: $0, now: now) }
            .sorted { lhs, rhs in
                switch (lhs.nextDate, rhs.nextDate) {
                case let (l?, r?): return l < r
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none):
                    return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }
            }
    }

    /// La próxima vez que suena, contando todos sus horarios (no solo el
    /// principal), igual que la lista de la app.
    @MainActor
    static func nextRing(of reminder: Reminder, after now: Date) -> Date? {
        reminder.allSchedules
            .compactMap {
                RecurrenceEngine.nextOccurrences(rule: $0.recurrence, baseDate: $0.date, count: 1, now: now).first
            }
            .filter { $0 > now }
            .min()
    }
}

nonisolated struct AlarmEntityQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [AlarmEntity.ID]) async throws -> [AlarmEntity] {
        let wanted = Set(identifiers)
        return AlarmEntity.all().filter { wanted.contains($0.id) }
    }

    /// Lo que la persona dice o escribe («gimnasio», «pastilla»).
    @MainActor
    func entities(matching string: String) async throws -> [AlarmEntity] {
        let needle = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = AlarmEntity.all()
        guard !needle.isEmpty else { return all }
        return all.filter { $0.title.localizedStandardContains(needle) }
    }

    /// Las que Siri y Atajos ofrecen, y con las que el sistema arma las frases
    /// con nombre de alarma de `CalarmAppShortcuts`.
    @MainActor
    func suggestedEntities() async throws -> [AlarmEntity] {
        Array(AlarmEntity.all().prefix(30))
    }
}

/// Mantiene al día el índice del sistema y las frases de Siri que llevan el
/// nombre de una alarma. Calarmi no pone nada más en Spotlight, así que se
/// borra todo y se vuelve a escribir: con pocas alarmas es instantáneo y no
/// quedan alarmas borradas en las búsquedas.
@MainActor
enum AlarmEntityIndex {
    static func refresh() {
        let entities = AlarmEntity.all()
        Task {
            let index = CSSearchableIndex.default()
            try? await index.deleteAllSearchableItems()
            try? await index.indexAppEntities(entities)
        }
        CalarmAppShortcuts.updateAppShortcutParameters()
    }
}
