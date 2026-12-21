//
//  AppOpenRequests.swift
//  Calarm
//
//  Peticiones para abrir una pantalla que llegan de fuera de la interfaz: el
//  toque en una notificación, Siri o Spotlight. Se guardan además de
//  publicarse, porque si la app arranca en frío la pantalla que las atiende
//  todavía no está escuchando (mismo patrón que `NewAlarmRequest`).
//

import Foundation

extension Notification.Name {
    /// Cambiar de pestaña; la pestaña está en `TabRequest`.
    static let calarmOpenTab = Notification.Name("CalarmOpenTab")
}

/// Abrir una alarma en su editor.
enum OpenReminderRequest {
    private static var pending: UUID?

    static func post(_ id: UUID) {
        pending = id
        NotificationCenter.default.post(name: .calarmOpenReminder, object: id)
    }

    /// La alarma pedida, una sola vez por petición.
    static func consume() -> UUID? {
        defer { pending = nil }
        return pending
    }
}

/// Mostrar una pestaña.
enum TabRequest {
    private static var pending: ContentView.TabID?

    static func post(_ tab: ContentView.TabID) {
        pending = tab
        NotificationCenter.default.post(name: .calarmOpenTab, object: nil)
    }

    static func consume() -> ContentView.TabID? {
        defer { pending = nil }
        return pending
    }
}
