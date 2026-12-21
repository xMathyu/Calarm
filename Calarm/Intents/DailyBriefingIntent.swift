//
//  DailyBriefingIntent.swift
//  Calarm
//
//  Siri intent: "Hey Siri, Calarm qué tengo hoy". Reads today's enabled
//  reminders from SwiftData and asks Apple Intelligence to summarize them
//  into a natural spoken response.
//

import AppIntents
import FoundationModels
import Foundation
import SwiftData

struct DailyBriefingIntent: AppIntent {
    static let title: LocalizedStringResource = "Resumen del día"
    static let description = IntentDescription(
        "Calarmi te dice qué alarmas tienes hoy con un resumen natural.",
        categoryName: "Alarmas"
    )
    static let openAppWhenRun: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let items = Self.todayItems()

        guard !items.isEmpty else {
            return .result(dialog: "No tienes alarmas para hoy.")
        }

        let dialog = await Self.naturalSummary(for: items)
            ?? Self.fallbackSummary(for: items)

        return .result(dialog: IntentDialog(stringLiteral: dialog))
    }

    // MARK: - Data

    /// One alarm ringing today, already resolved to the time it rings.
    private struct TodayItem {
        let title: String
        let category: String
        let time: Date
    }

    /// Today's enabled alarms in the order they ring. Every schedule counts (not
    /// just the main one), and so do the ones that already rang earlier today.
    @MainActor
    private static func todayItems() -> [TodayItem] {
        let context = CalarmModelContainer.shared.mainContext
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay

        let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
        return reminders
            .filter(\.isEnabled)
            .compactMap { reminder -> TodayItem? in
                let first = reminder.allSchedules
                    .flatMap {
                        RecurrenceEngine.occurrences(rule: $0.recurrence, baseDate: $0.date, from: startOfDay, to: endOfDay)
                    }
                    .min()
                guard let first else { return nil }
                return TodayItem(title: reminder.title, category: reminder.category.localizedTitle, time: first)
            }
            .sorted { $0.time < $1.time }
    }

    // MARK: - Summarization

    @MainActor
    private static func naturalSummary(for items: [TodayItem]) async -> String? {
        guard case .available = SystemLanguageModel.default.availability else {
            return nil
        }

        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short
        timeFormatter.dateStyle = .none
        timeFormatter.locale = LocalizationManager.shared.currentLocale

        let lines = items.map { item in
            "- \(timeFormatter.string(from: item.time)): \(item.title) [\(item.category)]"
        }.joined(separator: "\n")

        let instructions = Instructions("""
        You are a personal assistant for the Calarmi app. Given today's alarms, \
        produce a brief spoken summary in the user's language (under 60 words). \
        Group similar items when natural (e.g. "tienes 3 reuniones esta mañana"). \
        Use the locale's time format. Be warm but concise. Do NOT include a \
        greeting like "Hello" — start straight with the briefing. End with a \
        short closing if appropriate.
        """)

        let session = LanguageModelSession(
            model: SystemLanguageModel.default,
            instructions: instructions
        )

        let prompt = """
        User locale: \(LocalizationManager.shared.currentLocale.identifier)
        Number of alarms today: \(items.count)
        Today's alarms:
        \(lines)

        Generate the spoken summary now.
        """

        do {
            let response = try await session.respond(to: prompt)
            let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : text
        } catch {
            return nil
        }
    }

    /// Plain fallback when Apple Intelligence isn't available.
    @MainActor
    private static func fallbackSummary(for items: [TodayItem]) -> String {
        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short
        timeFormatter.dateStyle = .none
        timeFormatter.locale = LocalizationManager.shared.currentLocale

        let parts = items.prefix(5).map { item in
            "\(timeFormatter.string(from: item.time)) \(item.title)"
        }
        let list = parts.joined(separator: ", ")
        return appLocalized("Hoy tienes: \(list).")
    }
}
