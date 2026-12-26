//
//  AlarmControlIntents.swift
//  Calarm
//
//  Siri y Atajos sobre una alarma que ya existe: activarla, desactivarla (sin
//  borrarla) y abrirla en la app. «Oye Siri, desactiva Gimnasio en Calarmi».
//

import AppIntents
import Foundation
import SwiftData

struct DisableAlarmIntent: AppIntent {
    static let title: LocalizedStringResource = "Desactivar alarma"
    static let description = IntentDescription(
        "Desactiva una alarma de Calarmi sin borrarla. Puedes volver a activarla cuando quieras.",
        categoryName: "Alarmas"
    )
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Alarma")
    var alarm: AlarmEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Desactivar \(\.$alarm)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<AlarmEntity> & ProvidesDialog {
        let updated = try await AlarmIntentActions.setEnabled(false, alarmID: alarm.id)
        return .result(value: updated, dialog: "Listo, desactivé '\(updated.title)'.")
    }
}

struct EnableAlarmIntent: AppIntent {
    static let title: LocalizedStringResource = "Activar alarma"
    static let description = IntentDescription(
        "Vuelve a activar una alarma de Calarmi que estaba desactivada.",
        categoryName: "Alarmas"
    )
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Alarma")
    var alarm: AlarmEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Activar \(\.$alarm)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<AlarmEntity> & ProvidesDialog {
        let updated = try await AlarmIntentActions.setEnabled(true, alarmID: alarm.id)
        guard let next = updated.nextDate else {
            return .result(value: updated, dialog: "Activé '\(updated.title)', pero ya no tiene una próxima vez para sonar.")
        }
        let formatter = DateFormatter()
        formatter.locale = LocalizationManager.shared.currentLocale
        formatter.dateStyle = .full
        formatter.timeStyle = .short
        return .result(value: updated, dialog: "Listo, '\(updated.title)' suena el \(formatter.string(from: next)).")
    }
}

/// Abre una alarma en su editor. También es lo que corre al tocar una alarma
/// en los resultados de Spotlight.
struct OpenAlarmIntent: OpenIntent {
    static let title: LocalizedStringResource = "Abrir alarma"
    static let description = IntentDescription(
        "Abre una alarma en Calarmi para verla o cambiarla.",
        categoryName: "Alarmas"
    )
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Alarma")
    var target: AlarmEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        OpenReminderRequest.post(target.id)
        return .result()
    }
}

nonisolated enum AlarmIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notFound: "No encontré esa alarma en Calarmi."
        }
    }
}

/// Lo que hacen los intents al tocar una alarma: lo mismo que el asistente con
/// IA cuando edita una (guardar, reprogramar AlarmKit y avisar a quien la
/// comparte), más el widget y el índice de Spotlight.
@MainActor
enum AlarmIntentActions {
    static func setEnabled(_ enabled: Bool, alarmID: UUID) async throws -> AlarmEntity {
        let container = CalarmModelContainer.shared
        let context = container.mainContext
        let descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == alarmID })
        guard let reminder = try context.fetch(descriptor).first else {
            throw AlarmIntentError.notFound
        }
        reminder.isEnabled = enabled
        MutedCountdownAlarmsStore.remember(isEnabled: enabled, for: reminder)
        reminder.updatedAt = Date()
        try context.save()

        let alarmScheduler = AlarmScheduler(store: AlarmStore())
        let scheduler = ReminderScheduler(scheduler: alarmScheduler, settings: AppSettings())
        if enabled {
            _ = try? await alarmScheduler.requestAuthorization()
        }
        await scheduler.syncAlarms(for: reminder)
        NotificationCenter.default.post(name: .calarmLocalRemindersChanged, object: reminder.id)
        didChangeAlarms()
        return AlarmEntity(reminder: reminder)
    }

    /// Después de crear o cambiar una alarma desde Siri: el widget y Spotlight
    /// se enteran sin esperar a que se abra la app.
    static func didChangeAlarms() {
        WidgetSnapshotWriter.update(container: CalarmModelContainer.shared)
        AlarmEntityIndex.refresh()
    }
}
