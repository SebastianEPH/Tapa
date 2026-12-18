import AppKit
import Foundation

/// Busca la última versión publicada por el pipeline en GitHub Releases y se reemplaza a sí misma.
@MainActor
final class Actualizador: ObservableObject {
    static let shared = Actualizador()
    private static let repo = "SebastianEPH/Tapa"

    @Published private(set) var estado: String?
    @Published private(set) var ocupado = false

    var versionActual: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }

    private var buildActual: Int {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0
    }

    private struct Release: Decodable {
        let tag_name: String
        let assets: [Asset]
    }
    private struct Asset: Decodable {
        let name: String
        let browser_download_url: URL
    }

    func actualizar() {
        guard !ocupado else { return }
        ocupado = true
        estado = "Buscando actualización…"
        Task {
            do {
                if try await descargarEInstalar() { return }
                estado = "Ya tienes la última versión"
            } catch {
                estado = "No se pudo actualizar: \(error.localizedDescription)"
            }
            ocupado = false
        }
    }

    /// Devuelve true si instaló una versión nueva (la app se reinicia).
    private func descargarEInstalar() async throws -> Bool {
        var pedido = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
        pedido.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        pedido.cachePolicy = .reloadIgnoringLocalCacheData
        let (datos, _) = try await URLSession.shared.data(for: pedido)
        let release = try JSONDecoder().decode(Release.self, from: datos)

        // El tag es "build-N", con N el número de ejecución del pipeline.
        let nuevo = Int(release.tag_name.split(separator: "-").last ?? "") ?? 0
        guard nuevo > buildActual else { return false }
        guard let zip = release.assets.first(where: { $0.name.hasSuffix(".zip") }) else {
            throw Falla(mensaje: "la versión no trae el .zip")
        }

        estado = "Descargando versión \(nuevo)…"
        let (temporal, _) = try await URLSession.shared.download(from: zip.browser_download_url)
        let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("tapa-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        guard ejecutar("/usr/bin/ditto", ["-x", "-k", temporal.path, carpeta.path]) else {
            throw Falla(mensaje: "no se pudo descomprimir")
        }
        let nueva = carpeta.appendingPathComponent("Tapa.app")
        guard FileManager.default.fileExists(atPath: nueva.path) else {
            throw Falla(mensaje: "el .zip no contiene Tapa.app")
        }
        ejecutar("/usr/bin/xattr", ["-cr", nueva.path])

        // Un script aparte espera a que esta app cierre, reemplaza el bundle y la abre de nuevo.
        let destino = Bundle.main.bundlePath
        let script = """
        while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.5; done
        rm -rf "\(destino)" && ditto "\(nueva.path)" "\(destino)" && open "\(destino)"
        rm -rf "\(carpeta.path)"
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-c", script]
        try p.run()

        estado = "Instalando versión \(nuevo)…"
        NSApp.terminate(nil)
        return true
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
