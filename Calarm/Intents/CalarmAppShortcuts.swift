//
//  CalarmAppShortcuts.swift
//  Calarm
//
//  Declares the Siri phrases and Spotlight/Action Button entries that
//  Calarm exposes to the system. Apple auto-discovers this provider — no
//  Info.plist or App Store Connect setup required.
//

import AppIntents

struct CalarmAppShortcuts: AppShortcutsProvider {
    /// Up to 10 shortcuts can be registered. Each `phrases` entry MUST contain
    /// `\(.applicationName)` (Apple enforces this so users know which app
    /// will run). The shortcuts appear in:
    ///   • Spotlight (swipe down → type "alarma")
    ///   • Shortcuts app (browse by app)
    ///   • Siri (when the user includes "Calarmi" in the phrase; Info.plist ›
    ///     INAlternativeAppNames lists how dictation tends to hear it)
    ///   • Action Button on iPhone 15 Pro and newer (configurable)
    ///   • Apple Intelligence suggestions (proactive)
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CreateAlarmIntent(),
            phrases: [
                "Crear alarma en \(.applicationName)",
                "Nueva alarma en \(.applicationName)",
                "Pon una alarma en \(.applicationName)",
                "Programa una alarma en \(.applicationName)",
                "Agrega una alarma en \(.applicationName)",
                "\(.applicationName) nueva alarma",
                "\(.applicationName) crear alarma",
                // App-name-leading variants. When the app name comes first, Siri
                // routes to Calarm far more reliably than when "pon una alarma…"
                // leads (which the system's built-in alarm domain tends to grab).
                "\(.applicationName) pon una alarma",
                "\(.applicationName) agenda una alarma",
                // Preposition variants. Siri matches phrases nearly literally, so
                // "set an alarm AT Calarm" misses "…IN Calarm" and the utterance
                // falls through to the system Clock domain.
                "Ponme una alarma en \(.applicationName)",
                "Pon una alarma con \(.applicationName)",
            ],
            shortTitle: "Nueva alarma",
            systemImageName: "alarm.fill"
        )
        AppShortcut(
            intent: CreateAlarmFromTextIntent(),
            phrases: [
                "Recuérdame con \(.applicationName)",
                "\(.applicationName) entiende esto",
                "Crear alarma con IA en \(.applicationName)",
                "Pídele a \(.applicationName) que cree una alarma",
                "\(.applicationName) inteligente",
            ],
            shortTitle: "Alarma con IA",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: DailyBriefingIntent(),
            phrases: [
                "Qué tengo hoy en \(.applicationName)",
                "\(.applicationName) qué tengo hoy",
                "\(.applicationName) resumen del día",
                "Resumen del día en \(.applicationName)",
                "\(.applicationName) mis alarmas de hoy",
                "Alarmas de hoy en \(.applicationName)",
            ],
            shortTitle: "Resumen del día",
            systemImageName: "sun.max.fill"
        )
        AppShortcut(
            intent: NextAlarmIntent(),
            phrases: [
                "Cuál es mi próxima alarma en \(.applicationName)",
                "\(.applicationName) cuál es mi próxima alarma",
                "\(.applicationName) próxima alarma",
                "Próxima alarma en \(.applicationName)",
                "\(.applicationName) cuándo es mi siguiente alarma",
            ],
            shortTitle: "Próxima alarma",
            systemImageName: "clock.fill"
        )
        // Con el nombre de una alarma: el sistema arma una frase por cada una de
        // las que da `AlarmEntityQuery.suggestedEntities()` («desactiva Gimnasio
        // en Calarmi»). Se mantienen al día con `AlarmEntityIndex.refresh()`.
        // "Desactiva" y no "apaga": "apaga la alarma" es lo que se le dice a
        // Siri para callar la que está sonando.
        AppShortcut(
            intent: DisableAlarmIntent(),
            phrases: [
                "Desactiva \(\.$alarm) en \(.applicationName)",
                "\(.applicationName) desactiva \(\.$alarm)",
                "Desactiva una alarma en \(.applicationName)",
                "\(.applicationName) desactiva una alarma",
            ],
            shortTitle: "Desactivar alarma",
            systemImageName: "alarm"
        )
        AppShortcut(
            intent: EnableAlarmIntent(),
            phrases: [
                "Activa \(\.$alarm) en \(.applicationName)",
                "\(.applicationName) activa \(\.$alarm)",
                "Activa una alarma en \(.applicationName)",
                "\(.applicationName) activa una alarma",
            ],
            shortTitle: "Activar alarma",
            systemImageName: "alarm.fill"
        )
        AppShortcut(
            intent: OpenAlarmIntent(),
            phrases: [
                "Abre \(\.$target) en \(.applicationName)",
                "\(.applicationName) abre \(\.$target)",
                "Muestra \(\.$target) en \(.applicationName)",
            ],
            shortTitle: "Abrir alarma",
            systemImageName: "bell.fill"
        )
    }

    /// Tint color for the shortcut tile in the Shortcuts app — matches the
    /// app's accent (orange).
    static let shortcutTileColor: ShortcutTileColor = .orange
}
