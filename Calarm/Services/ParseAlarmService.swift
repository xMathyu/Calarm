//
//  ParseAlarmService.swift
//  Calarm
//
//  Wraps the Foundation Models framework (Apple Intelligence on-device LLM)
//  to extract structured alarm data from natural language input.
//
//  Example input: "Cumple de mi mamá el 15 de marzo todos los años a las 8am"
//  Output: title="Cumpleaños de mamá", date=2026-03-15T08:00, recurrence=yearly, …
//

import FoundationModels
import Foundation

/// Structured output the language model fills in.
@Generable
struct ParsedAlarmDraft: Sendable {
    @Guide(description: "Short, clear title for the alarm — in the user's language. Do NOT include the date or time.")
    let title: String

    @Guide(description: "When the alarm fires, ISO 8601 format like 2026-03-15T08:00:00. Must be in the future.")
    let dateISO: String

    @Guide(description: "Category. Pick exactly one of: birthday, anniversary, event, reminder, other.")
    let category: String

    @Guide(description: "Recurrence. Pick exactly one of: once, daily, weekly, monthly, yearly. Base it on how often the user says it repeats, NEVER on a word inside the alarm's name. A named weekday ('todos los lunes') → weekly.")
    let recurrence: String

    @Guide(description: "Weekday names, ONLY when the user names specific days. English lowercase: monday, tuesday, wednesday, thursday, friday, saturday, sunday. 'todos los lunes' → [\"monday\"]. 'martes y jueves' → [\"tuesday\", \"thursday\"]. Empty array when no day was named.")
    let weekdays: [String]

    @Guide(description: "Minutes before the alarm to alert the user. 0 means at the moment. Examples: [0], [5], [0, 60], [0, 60, 1440]. Default to [0] if user does not specify.")
    let leadTimesMinutes: [Int]
}

/// Service that parses natural language alarm requests via Apple Intelligence.
@MainActor
final class ParseAlarmService {
    static let shared = ParseAlarmService()
    private init() {}

    enum ParseError: LocalizedError {
        case modelUnavailable(reason: String)
        case parseFailed(any Error)

        var errorDescription: String? {
            switch self {
            case .modelUnavailable(let reason):
                return "Apple Intelligence no está disponible: \(reason)"
            case .parseFailed(let error):
                return "No pude entender la alarma: \(error.localizedDescription)"
            }
        }
    }

    /// True when Apple Intelligence is set up and the device can run the model.
    var isAvailable: Bool {
        switch SystemLanguageModel.default.availability {
        case .available: return true
        default: return false
        }
    }

    /// Parses `input` into structured fields using the on-device model.
    /// Throws if the model isn't available or the response can't be generated.
    func parse(_ input: String, locale: Locale) async throws -> ParsedAlarmDraft {
        switch SystemLanguageModel.default.availability {
        case .available:
            break
        case .unavailable(.deviceNotEligible):
            throw ParseError.modelUnavailable(reason: "este dispositivo no soporta Apple Intelligence")
        case .unavailable(.appleIntelligenceNotEnabled):
            throw ParseError.modelUnavailable(reason: "activa Apple Intelligence en Ajustes → Apple Intelligence & Siri")
        case .unavailable(.modelNotReady):
            throw ParseError.modelUnavailable(reason: "el modelo aún se está descargando, intenta más tarde")
        case .unavailable(let reason):
            throw ParseError.modelUnavailable(reason: "\(reason)")
        }

        let now = Date()
        let tz = TimeZone.current
        let localFormatter = DateFormatter()
        localFormatter.locale = Locale(identifier: "en_US_POSIX")
        localFormatter.timeZone = tz
        localFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let nowLocal = localFormatter.string(from: now)
        let offsetHours = Double(tz.secondsFromGMT(for: now)) / 3600.0
        let offsetSign = offsetHours >= 0 ? "+" : ""
        // Hand the model the next two weeks already resolved. The on-device
        // model is weak at calendar math and otherwise returns the wrong day —
        // notably tomorrow for "hoy". The chat avoids this the same way.
        let upcomingDays = AssistantService.upcomingDaysText(from: now, timeZone: tz)

        let instructions = Instructions("""
        You are an alarm parser for the Calarmi iOS app. Given a user's natural-language \
        description, extract structured alarm data and respond ONLY with the requested fields.

        Current LOCAL date/time: \(nowLocal)
        User timezone: \(tz.identifier) (UTC\(offsetSign)\(String(format: "%g", offsetHours)))
        The next days — look dates up HERE, never compute them yourself. A day
        number with no month ("el 20", "el sábado 14") is the next date in this
        list with that number:
        \(upcomingDays)

        Rules:
        - title: short, in the user's language. Do NOT include date or time.
        - dateISO: ALWAYS in the user's LOCAL timezone using the naive format \
          "YYYY-MM-DDTHH:MM:SS" (no Z, no timezone offset). When the user says \
          "a las 2pm" → 14:00:00, NOT 19:00:00. Must be in the future.
        - "hoy" / "today" ALWAYS keeps today's date from the list above. If only \
          a time is given, use TODAY when that clock time has not passed yet, and \
          only then TOMORROW. Never jump a day ahead when the user said today.
        - category: pick closest from [birthday, anniversary, event, reminder, other].
        - recurrence: pick from [once, daily, weekly, monthly, yearly]. Default once. \
          Read the FREQUENCY the user states, never a word inside the alarm's name — \
          meetings are often called "daily", "weekly" or "mensual". \
          "mi daily todos los lunes" → weekly + weekdays ["monday"], NOT daily.
        - weekdays: fill ONLY when the user names days of the week — "todos los lunes" \
          → ["monday"], "martes y jueves" → ["tuesday","thursday"], "entre semana" → \
          monday…friday. Otherwise []. When filled, recurrence must be weekly and \
          dateISO must be the NEXT occurrence of that weekday.
        - leadTimesMinutes: list of minutes before. [0]=at-start, [0,60]=at-start and 1h before, [1440]=1 day. Default [0].

        Be concise. Respect the user's language (Spanish, English or Portuguese).
        """)

        let session = LanguageModelSession(
            model: SystemLanguageModel.default,
            instructions: instructions
        )

        let prompt = """
        Current local date/time: \(nowLocal)
        User locale: \(locale.identifier)
        Parse this alarm request and return the structured fields:
        "\(input)"
        """

        do {
            let response = try await session.respond(
                to: prompt,
                generating: ParsedAlarmDraft.self
            )
            return response.content
        } catch {
            throw ParseError.parseFailed(error)
        }
    }
}
