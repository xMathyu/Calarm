//
//  NextAlarmIntent.swift
//  Calarm
//
//  App Intent for "¿cuál es mi próxima alarma?" — Siri reads back the soonest
//  upcoming alarm. Runs silently, computing the next occurrence the same way the
//  app's list does.
//

import AppIntents
import Foundation

struct NextAlarmIntent: AppIntent {
    static let title: LocalizedStringResource = "Próxima alarma"
    static let description = IntentDescription(
        "Dice cuál es tu próxima alarma en Calarmi.",
        categoryName: "Alarmas"
    )
    static let openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // `AlarmEntity` cuenta todos los horarios de cada alarma, no solo el
        // principal: una alarma con un horario extra más cercano también vale.
        guard let next = AlarmEntity.all().first(where: { $0.nextDate != nil }),
              let date = next.nextDate else {
            return .result(dialog: "No tienes alarmas próximas.")
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .short
        formatter.locale = LocalizationManager.shared.currentLocale
        let formattedDate = formatter.string(from: date)

        return .result(dialog: "Tu próxima alarma es '\(next.title)' el \(formattedDate).")
    }
}
