import AppIntents

struct SuspenderEnUnaHora: AppIntent {
    static let title: LocalizedStringResource = "Suspender en 1 hora"
    static let description = IntentDescription("Con la tapa cerrada, la Mac se suspende después de 1 hora.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try Control.shared.cambiar(.unaHora)
        return .result(dialog: "Listo, se suspenderá 1 hora después de cerrar la tapa.")
    }
}

struct NuncaSuspender: AppIntent {
    static let title: LocalizedStringResource = "Nunca suspender"
    static let description = IntentDescription("La Mac sigue encendida aunque cierres la tapa.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try Control.shared.cambiar(.nunca)
        return .result(dialog: "Listo, no se suspenderá al cerrar la tapa.")
    }
}

struct SuspensionNormal: AppIntent {
    static let title: LocalizedStringResource = "Suspensión normal"
    static let description = IntentDescription("La Mac se suspende al cerrar la tapa, como siempre.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try Control.shared.cambiar(.normal)
        return .result(dialog: "Listo, la Mac se suspenderá al cerrar la tapa, como siempre.")
    }
}

struct Atajos: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SuspenderEnUnaHora(), phrases: [
            "\(.applicationName) en una hora",
            "Pon \(.applicationName) en una hora",
        ], shortTitle: "Suspender en 1 hora", systemImageName: "timer")
        AppShortcut(intent: NuncaSuspender(), phrases: [
            "\(.applicationName) nunca",
            "Pon \(.applicationName) en nunca",
            "Activa \(.applicationName)",
        ], shortTitle: "Nunca suspender", systemImageName: "infinity")
        AppShortcut(intent: SuspensionNormal(), phrases: [
            "\(.applicationName) normal",
            "Desactiva \(.applicationName)",
        ], shortTitle: "Suspensión normal", systemImageName: "moon")
    }
}
