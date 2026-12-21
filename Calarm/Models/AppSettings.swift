//
//  AppSettings.swift
//  Calarm
//

import Foundation
import Observation
import SwiftUI

/// User-selectable appearance override.
enum AppearanceMode: Int, CaseIterable, Identifiable, Sendable {
    case system = 0
    case light = 1
    case dark = 2

    var id: Int { rawValue }

    var localizedTitle: String {
        switch self {
        case .system: appLocalized("Automático")
        case .light: appLocalized("Claro")
        case .dark: appLocalized("Oscuro")
        }
    }

    var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        }
    }

    /// Maps to SwiftUI's `preferredColorScheme`. `nil` = follow system.
    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// User-selectable language. `system` follows the iPhone's preferred language.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case spanish = "es"
    case english = "en"
    case portuguese = "pt-BR"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .system: appLocalized("Automático")
        case .spanish: appLocalized("Español")
        case .english: appLocalized("Inglés")
        case .portuguese: appLocalized("Portugués")
        }
    }

    var flag: String {
        switch self {
        case .system: "globe"
        case .spanish: "globe.europe.africa.fill"
        case .english: "globe.americas.fill"
        case .portuguese: "globe.americas"
        }
    }

    /// Language code used by `Bundle.path(forResource:ofType:)`. `nil` for system.
    var bundleLanguageCode: String? {
        switch self {
        case .system: nil
        case .spanish: "es"
        case .english: "en"
        case .portuguese: "pt-BR"
        }
    }
}

@Observable
final class AppSettings {
    private let defaults: UserDefaults

    private enum Key {
        static let snooze = "settings.snooze"
        static let defaultLeadTime = "settings.defaultLeadTime"
        static let alarmTone = "settings.alarmTone"
        static let alarmsEnabled = "settings.alarmsEnabled"
        static let onboardingCompleted = "settings.onboardingCompleted"
        static let teamsDetectionEnabled = "settings.teamsDetectionEnabled"
        static let delegationEnabled = "settings.delegationEnabled"
        static let selectedCalendarIDs = "settings.selectedCalendarIDs"
        static let onlyAttendingEvents = "settings.onlyAttendingEvents"
        static let calendarMirrorEnabled = "settings.calendarMirrorEnabled"
        static let engagementNotificationsEnabled = "settings.engagementNotificationsEnabled"
        static let countdown = "settings.countdown"
        static let appearance = "settings.appearance"
        static let language = "settings.language"
        static let accentColorHex = "settings.accentColorHex"
    }

    /// Curated accent presets shown in Settings. First is the app default.
    static let accentPresets: [String] = [
        "#FF6633", // default orange
        "#007AFF", // blue
        "#5856D6", // indigo
        "#AF52DE", // purple
        "#FF2D55", // pink
        "#FF3B30", // red
        "#34C759", // green
        "#00C7BE", // teal
        "#FFCC00", // yellow
        "#8E8E93", // gray
    ]

    var snoozeInterval: SnoozeInterval {
        didSet { defaults.set(snoozeInterval.rawValue, forKey: Key.snooze) }
    }

    /// Con cuánta anticipación suena una alarma que no eligió su propio aviso:
    /// las alarmas nuevas del editor y los eventos del calendario sin ajustes
    /// propios. "Al momento" mantiene el comportamiento de siempre.
    var defaultLeadTime: AlarmLeadTime {
        didSet { defaults.set(defaultLeadTime.rawValue, forKey: Key.defaultLeadTime) }
    }

    /// El mismo valor, leído sin instancia: el `init` de una vista siembra su
    /// estado antes de poder tocar el entorno. `didSet` escribe en cuanto cambia,
    /// así que las dos lecturas nunca se separan.
    static func storedDefaultLeadTime(defaults: UserDefaults = .standard) -> AlarmLeadTime {
        (defaults.object(forKey: Key.defaultLeadTime) as? Int)
            .flatMap(AlarmLeadTime.init(rawValue:)) ?? .atStart
    }

    /// Cuánto dura la cuenta regresiva que se ve antes de que suene una alarma.
    /// Apagada por defecto: quien no la pida no ve nada nuevo.
    var countdown: AlarmCountdown {
        didSet { defaults.set(countdown.rawValue, forKey: Key.countdown) }
    }

    /// Tono predeterminado de las alarmas. Cada alarma puede sobrescribirlo.
    var alarmTone: AlarmTone {
        didSet { defaults.set(alarmTone.rawValue, forKey: Key.alarmTone) }
    }

    var alarmsEnabled: Bool {
        didSet { defaults.set(alarmsEnabled, forKey: Key.alarmsEnabled) }
    }

    var onboardingCompleted: Bool {
        didSet { defaults.set(onboardingCompleted, forKey: Key.onboardingCompleted) }
    }

    var teamsDetectionEnabled: Bool {
        didSet { defaults.set(teamsDetectionEnabled, forKey: Key.teamsDetectionEnabled) }
    }

    /// When on, trusted helpers the user invites can see and manage all of this
    /// user's alarms (the "Personas de confianza" / delegation feature).
    var delegationEnabled: Bool {
        didSet { defaults.set(delegationEnabled, forKey: Key.delegationEnabled) }
    }

    /// Los calendarios que Calarm mira. `nil` = todos los del usuario, que es
    /// como arranca y lo que hacía antes de que se pudiera elegir.
    var selectedCalendarIDs: Set<String>? {
        didSet {
            if let ids = selectedCalendarIDs {
                defaults.set(Array(ids), forKey: Key.selectedCalendarIDs)
            } else {
                defaults.removeObject(forKey: Key.selectedCalendarIDs)
            }
        }
    }

    /// Cuando está activo, los eventos que la persona declinó y los que son de
    /// otra persona (los ve por un calendario compartido) no llevan alarma, a
    /// menos que les haya puesto avisos a mano.
    var onlyAttendingEvents: Bool {
        didSet { defaults.set(onlyAttendingEvents, forKey: Key.onlyAttendingEvents) }
    }

    /// Escribir cada alarma activa en un calendario «Calarm» del Calendario del
    /// sistema (ver `CalendarMirrorService`). Apagado por defecto.
    var calendarMirrorEnabled: Bool {
        didSet { defaults.set(calendarMirrorEnabled, forKey: Key.calendarMirrorEnabled) }
    }

    /// Avisos de eventos próximos e ideas para usar la app, que solo llegan si
    /// la persona lleva días sin abrirla (ver `EngagementNotifications`).
    /// Encendido por defecto.
    var engagementNotificationsEnabled: Bool {
        didSet { defaults.set(engagementNotificationsEnabled, forKey: Key.engagementNotificationsEnabled) }
    }

    var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: Key.appearance) }
    }

    var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
            LocalizationManager.shared.apply(language)
        }
    }

    /// User-chosen accent color as a hex string, or nil to use the app default.
    var accentColorHex: String? {
        didSet {
            if let hex = accentColorHex {
                defaults.set(hex, forKey: Key.accentColorHex)
            } else {
                defaults.removeObject(forKey: Key.accentColorHex)
            }
            Theme.shared.accent = accentColor
        }
    }

    /// Resolved accent color — the custom one if set, otherwise the asset default.
    ///
    /// The asset is named explicitly instead of `Color.accentColor`: that one is
    /// "the accent of the context" and, passed to `.tint`, it can resolve to the
    /// system blue if UIKit was already busy before the first frame — the App
    /// Store screenshot runs (`-seedDemoData`) came out blue because of it.
    var accentColor: Color {
        accentColorHex.flatMap(Color.init(hex:)) ?? Color("AccentColor")
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedSnooze = defaults.object(forKey: Key.snooze) as? Int
        self.snoozeInterval = storedSnooze.flatMap(SnoozeInterval.init(rawValue:)) ?? .default
        self.defaultLeadTime = Self.storedDefaultLeadTime(defaults: defaults)
        let storedCountdown = defaults.object(forKey: Key.countdown) as? Int
        self.countdown = storedCountdown.flatMap(AlarmCountdown.init(rawValue:)) ?? .default
        self.alarmTone = defaults.string(forKey: Key.alarmTone).flatMap(AlarmTone.init(rawValue:)) ?? .default
        self.alarmsEnabled = defaults.object(forKey: Key.alarmsEnabled) as? Bool ?? true
        self.onboardingCompleted = defaults.bool(forKey: Key.onboardingCompleted)
        self.teamsDetectionEnabled = defaults.object(forKey: Key.teamsDetectionEnabled) as? Bool ?? true
        self.delegationEnabled = defaults.object(forKey: Key.delegationEnabled) as? Bool ?? false
        self.selectedCalendarIDs = (defaults.array(forKey: Key.selectedCalendarIDs) as? [String]).map(Set.init)
        self.onlyAttendingEvents = defaults.object(forKey: Key.onlyAttendingEvents) as? Bool ?? false
        self.calendarMirrorEnabled = defaults.object(forKey: Key.calendarMirrorEnabled) as? Bool ?? false
        self.engagementNotificationsEnabled = defaults.object(forKey: Key.engagementNotificationsEnabled) as? Bool ?? true
        let storedAppearance = defaults.object(forKey: Key.appearance) as? Int
        self.appearance = storedAppearance.flatMap(AppearanceMode.init(rawValue:)) ?? .system
        self.accentColorHex = defaults.string(forKey: Key.accentColorHex)
        let storedLanguage = defaults.string(forKey: Key.language)
        let resolvedLanguage = storedLanguage.flatMap(AppLanguage.init(rawValue:)) ?? .system
        self.language = resolvedLanguage
        // Apply on launch so the very first frame renders in the right language.
        LocalizationManager.shared.apply(resolvedLanguage)
        // Seed the global theme so the first frame uses the saved accent.
        Theme.shared.accent = accentColor
    }
}
