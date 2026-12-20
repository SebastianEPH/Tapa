import AppKit
import ServiceManagement
import SwiftUI

enum Modo: String {
    case unaHora, nunca, normal
}

/// Con `disablesleep` en 1 cerrar la tapa no suspende; la app decide cuándo hacerlo.
@MainActor
final class Control: ObservableObject {
    static let shared = Control()
    private static let espera: TimeInterval = 60 * 60
    private static let claveModo = "modo"

    @Published private(set) var modo: Modo
    @Published private(set) var error: String?

    private var cerradaDesde: Date?
    private var armado = false
    /// Tras pedir la suspensión, no se vuelve a desactivar hasta pasado este momento.
    private var pausaHasta = Date.distantPast
    private var timer: Timer?
    private var actividad: NSObjectProtocol?
    private var sigterm: DispatchSourceSignal?

    private init() {
        modo = Modo(rawValue: UserDefaults.standard.string(forKey: Self.claveModo) ?? "") ?? .unaHora
    }

    func iniciar() {
        guard timer == nil else { return }
        // Evita que App Nap retrase el reloj con la tapa cerrada.
        actividad = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "Vigilar la tapa")
        let t = Timer(timeInterval: 5, repeats: true) { _ in
            MainActor.assumeIsolated { Control.shared.revisar() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        signal(SIGTERM, SIG_IGN)
        let s = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        s.setEventHandler { NSApp.terminate(nil) }
        s.resume()
        sigterm = s
        armar(modo != .normal)
        revisar()
    }

    func cambiar(_ nuevo: Modo) throws {
        iniciar()
        modo = nuevo
        UserDefaults.standard.set(nuevo.rawValue, forKey: Self.claveModo)
        // La hora cuenta desde el cambio si la tapa ya estaba cerrada.
        cerradaDesde = nil
        pausaHasta = .distantPast
        armar(nuevo != .normal)
        revisar()
        if let error { throw Falla(mensaje: error) }
    }

    func suspender() {
        pausaHasta = Date().addingTimeInterval(30)
        cerradaDesde = nil
        armar(false)
        ejecutar("/usr/bin/pmset", ["sleepnow"])
    }

    func restaurar() { armar(false) }

    private func revisar() {
        // En normal macOS decide: la tapa cerrada suspende como siempre.
        guard modo != .normal else {
            cerradaDesde = nil
            if armado { armar(false) }
            return
        }
        guard Date() >= pausaHasta else { return }
        guard tapaCerrada() else {
            cerradaDesde = nil
            if !armado { armar(true) }
            return
        }
        // Ya se suspendió con la tapa cerrada: macOS manda hasta que se abra.
        guard armado, modo == .unaHora else { cerradaDesde = nil; return }
        let desde = cerradaDesde ?? Date()
        cerradaDesde = desde
        if Date().timeIntervalSince(desde) >= Self.espera { suspender() }
    }

    private func armar(_ activo: Bool) {
        let ok = ejecutar("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", activo ? "1" : "0"])
        if ok { armado = activo }
        error = ok ? nil : "No se pudo cambiar la suspensión"
    }

    private func tapaCerrada() -> Bool {
        let s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard s != 0 else { return false }
        defer { IOObjectRelease(s) }
        let v = IORegistryEntryCreateCFProperty(s, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)
        return v?.takeRetainedValue() as? Bool ?? false
    }

    @discardableResult
    private func ejecutar(_ ruta: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: ruta)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }
}

struct Falla: LocalizedError {
    let mensaje: String
    var errorDescription: String? { mensaje }
}

final class Delegado: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        Control.shared.iniciar()
        if SMAppService.mainApp.status != .enabled { try? SMAppService.mainApp.register() }
    }
    func applicationWillTerminate(_ n: Notification) { Control.shared.restaurar() }
}

@main
struct TapaApp: App {
    @NSApplicationDelegateAdaptor(Delegado.self) private var delegado
    @ObservedObject private var control = Control.shared
    @ObservedObject private var actualizador = Actualizador.shared

    var body: some Scene {
        MenuBarExtra {
            Text("Al cerrar la tapa")
            Picker("Al cerrar la tapa", selection: Binding(
                get: { control.modo }, set: { try? control.cambiar($0) })) {
                Label("Suspender en 1 hora", systemImage: "timer").tag(Modo.unaHora)
                Label("Nunca suspender", systemImage: "infinity").tag(Modo.nunca)
                Label("Normal (como macOS)", systemImage: "moon").tag(Modo.normal)
            }
            .pickerStyle(.inline)
            .labelsHidden()
            if let e = control.error { Text("⚠️ " + e) }
            Divider()
            Button("Suspender ahora") { control.suspender() }
            Divider()
            Button("Actualizar") { actualizador.actualizar() }
                .disabled(actualizador.ocupado)
            if let e = actualizador.estado { Text(e) }
            Text("Versión \(actualizador.versionActual)")
            Divider()
            Button("Salir") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: control.error != nil ? "exclamationmark.triangle"
                : control.modo == .nunca ? "infinity"
                : control.modo == .normal ? "moon" : "timer")
                .accessibilityLabel("Tapa")
        }
    }
}
