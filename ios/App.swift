import UIKit
import WebKit
import CryptoKit

let repo = "https://raw.githubusercontent.com/MarcUrquizu/hucha-loca/main/juego/"

struct Version: Decodable { let version: Int; let notas: String; let sha256: String }

/// El juego que se muestra: el que trae la app o el ultimo descargado.
enum Juego {
    static var archivo: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d.appendingPathComponent("juego.html")
    }
    static var incluida: Int {
        guard let u = Bundle.main.url(forResource: "version", withExtension: "json"), let d = try? Data(contentsOf: u),
              let v = try? JSONDecoder().decode(Version.self, from: d) else { return 1 }
        return v.version
    }
    static var bajada: Int {
        FileManager.default.fileExists(atPath: archivo.path) ? UserDefaults.standard.integer(forKey: "version") : 0
    }
    static var actual: Int { max(incluida, bajada) }
    static func datos() -> Data {
        if bajada > incluida, let d = try? Data(contentsOf: archivo) { return d }
        guard let u = Bundle.main.url(forResource: "index", withExtension: "html") else { return Data() }
        return (try? Data(contentsOf: u)) ?? Data()
    }
}

final class Servidor: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url else { return }
        let d = Juego.datos()
        t.didReceive(URLResponse(url: u, mimeType: "text/html", expectedContentLength: d.count, textEncodingName: "utf-8"))
        t.didReceive(d)
        t.didFinish()
    }
    func webView(_ webView: WKWebView, stop t: WKURLSchemeTask) {}
}

final class Pantalla: UIViewController {
    private var web: WKWebView!
    private var ocupado = false
    private var dijoNo = false
    private var ultima = Date.distantPast
    private let inicio = URL(string: "hucha://juego/")!

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        let fondo = UIColor(red: 10/255, green: 14/255, blue: 38/255, alpha: 1)
        view.backgroundColor = fondo
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(Servidor(), forURLScheme: "hucha")
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: .zero, configuration: c)
        web.isOpaque = false
        web.backgroundColor = fondo
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        let s = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: s.topAnchor), web.bottomAnchor.constraint(equalTo: s.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: s.leadingAnchor), web.trailingAnchor.constraint(equalTo: s.trailingAnchor)])
        web.load(URLRequest(url: inicio))
        NotificationCenter.default.addObserver(self, selector: #selector(activa), name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func activa() {
        guard Date().timeIntervalSince(ultima) > 600 else { return }
        ultima = Date()
        buscar()
    }

    private func bajar(_ archivo: String, _ listo: @escaping (Data?) -> Void) {
        let u = URL(string: repo + archivo + "?t=\(Int(Date().timeIntervalSince1970))")!
        let r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        URLSession.shared.dataTask(with: r) { d, res, _ in
            let bien = (res as? HTTPURLResponse)?.statusCode == 200
            DispatchQueue.main.async { listo(bien ? d : nil) }
        }.resume()
    }

    private func buscar() {
        if ocupado || dijoNo { return }
        ocupado = true
        bajar("version.json") { d in
            guard let d = d, let v = try? JSONDecoder().decode(Version.self, from: d), v.version > Juego.actual else {
                self.ocupado = false
                return
            }
            let a = UIAlertController(title: "Hay una nueva actualización", message: "Versión \(v.version)\n\n\(v.notas)", preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "No actualizar", style: .cancel) { _ in self.dijoNo = true; self.ocupado = false })
            a.addAction(UIAlertAction(title: "Actualizar", style: .default) { _ in self.actualizar(v) })
            self.present(a, animated: true)
        }
    }

    private func actualizar(_ v: Version) {
        bajar("index.html") { d in
            self.ocupado = false
            guard let d = d, SHA256.hash(data: d).map({ String(format: "%02x", $0) }).joined() == v.sha256.lowercased(),
                  (try? d.write(to: Juego.archivo, options: .atomic)) != nil else {
                let a = UIAlertController(title: "No se ha podido actualizar", message: "Prueba en unos minutos.", preferredStyle: .alert)
                a.addAction(UIAlertAction(title: "Vale", style: .default))
                self.present(a, animated: true)
                return
            }
            UserDefaults.standard.set(v.version, forKey: "version")
            self.web.load(URLRequest(url: self.inicio))
        }
    }
}

@main
final class App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = Pantalla()
        window?.makeKeyAndVisible()
        return true
    }
}
