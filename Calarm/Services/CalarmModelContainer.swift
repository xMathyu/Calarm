//
//  CalarmModelContainer.swift
//  Calarm
//
//  El contenedor de SwiftData, uno solo por proceso. La app y los intents de
//  Siri y Atajos lo comparten: si la app ya está abierta cuando Siri crea o
//  cambia una alarma, la lista la ve al instante, y no hay dos contenedores
//  sincronizando el mismo almacén con iCloud a la vez.
//

import Foundation
import SwiftData

enum CalarmModelContainer {
    static let shared: ModelContainer = make()

    /// Primero con iCloud (base privada); si CloudKit no está configurado para
    /// la compilación, solo local.
    private static func make() -> ModelContainer {
        let schema = CalarmSchema.schema
        let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            let localOnly = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            do {
                return try ModelContainer(for: schema, configurations: localOnly)
            } catch {
                fatalError("ModelContainer failed to initialize: \(error)")
            }
        }
    }
}
