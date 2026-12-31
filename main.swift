import Foundation
import SwiftUI
import AppKit
import WebKit

// SchoonTube: een eigen venster met alleen YouTube, een ingebouwde
// adblocker in de pagina zelf en SponsorBlock-achtig overslaan van
// gesponsorde stukken. Geen accounts of wachtwoorden in de app;
// inloggen doet Wesley zelf in het venster, en die sessie blijft
// bewaard in de eigen websitedata van de app.

final class AppModel: ObservableObject {
    @Published var adresTekst: String = ""
    @Published var kanTerug = false
    @Published var kanVooruit = false
    @Published var laadt = false
    @Published var reclamesOvergeslagen = 0
    @Published var sponsorsOvergeslagen = 0
    @Published var popupsWeggehaald = 0

    // Adblock-regels: ingebouwd, of de laatst opgehaalde update.
    @Published var regelsVersie = SchoonTubeLogic.ingebouwdeRegelsVersie
    @Published var aantalRegels = SchoonTubeLogic.ingebouwdAantalRegels
    @Published var regelsJSON = SchoonTubeLogic.adblockRegelsJSON
    @Published var regelsCSS = SchoonTubeLogic.ingebouwdeCSS
    @Published var detectieSelectoren = SchoonTubeLogic.ingebouwdeDetectieSelectoren
    @Published var detectieTeksten = SchoonTubeLogic.ingebouwdeDetectieTeksten
    @Published var laatsteAdblockUpdate: Date?
    @Published var adblockStatus = "Nog niet bijgewerkt; de ingebouwde regels werken."
    @Published var adblockBezig = false

    // SponsorBlock: segmenten komen live per video uit de openbare
    // database; hier bewaren we alleen de verbindingsstatus.
    @Published var laatsteSponsorControle: Date?
    @Published var sponsorStatus =
        "Nog niet gecontroleerd. Segmenten worden live per video opgehaald."
    @Published var sponsorBezig = false

    weak var webView: WKWebView?
    private var startControleGedaan = false

    init() {
        laatsteAdblockUpdate = UserDefaults.standard.object(
            forKey: "laatsteAdblockUpdate"
        ) as? Date
        laadOpgeslagenRegels()
        if laatsteAdblockUpdate != nil {
            adblockStatus = "Regels bijgewerkt op "
                + SchoonTubeLogic.datumTekst(laatsteAdblockUpdate) + "."
        }
    }

    private var regelsBestand: URL? {
        guard let basis = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first else { return nil }
        return basis
            .appendingPathComponent("SchoonTube", isDirectory: true)
            .appendingPathComponent("adblock-regels.json")
    }

    private func laadOpgeslagenRegels() {
        guard let bestand = regelsBestand,
              let data = try? Data(contentsOf: bestand),
              let update = SchoonTubeLogic.parseAdblockUpdate(data: data) else {
            return
        }
        regelsVersie = update.versie
        aantalRegels = update.aantalRegels
        regelsJSON = update.regelsJSON
        regelsCSS = update.css
        detectieSelectoren = update.detectieSelectoren
        detectieTeksten = update.detectieTeksten
    }

    // Bij starten automatisch bijwerken als de optie aan staat en de
    // laatste update minstens een dag geleden is.
    func startControle(autoAan: Bool) {
        guard !startControleGedaan else { return }
        startControleGedaan = true
        if SchoonTubeLogic.moetAutomatischUpdaten(
            aan: autoAan, laatsteUpdate: laatsteAdblockUpdate, nu: Date()
        ) {
            werkAdblockBij(handmatig: false)
        }
    }

    func werkAdblockBij(handmatig: Bool) {
        guard !adblockBezig, let url = URL(string: SchoonTubeLogic.adblockUpdateURL) else {
            return
        }
        adblockBezig = true
        adblockStatus = "Nieuwe adblock-regels ophalen…"
        var verzoek = URLRequest(url: url)
        verzoek.timeoutInterval = 20
        verzoek.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: verzoek) { [weak self] data, reactie, fout in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.adblockBezig = false
                let http = reactie as? HTTPURLResponse
                guard fout == nil, http?.statusCode == 200, let data = data,
                      let update = SchoonTubeLogic.parseAdblockUpdate(data: data) else {
                    self.adblockStatus = handmatig
                        ? "Bijwerken mislukt: geen internet of de server antwoordt niet. "
                            + "De oude regels blijven gewoon werken."
                        : "Automatisch bijwerken lukte niet (geen internet?). "
                            + "De oude regels blijven gewoon werken."
                    return
                }
                self.regelsVersie = update.versie
                self.aantalRegels = update.aantalRegels
                self.regelsJSON = update.regelsJSON
                self.regelsCSS = update.css
                self.detectieSelectoren = update.detectieSelectoren
                self.detectieTeksten = update.detectieTeksten
                self.laatsteAdblockUpdate = Date()
                UserDefaults.standard.set(self.laatsteAdblockUpdate, forKey: "laatsteAdblockUpdate")
                if let bestand = self.regelsBestand {
                    try? FileManager.default.createDirectory(
                        at: bestand.deletingLastPathComponent(),
                        withIntermediateDirectories: true
                    )
                    try? data.write(to: bestand, options: .atomic)
                }
                self.adblockStatus = "Gelukt: regels versie \(update.versie), "
                    + "\(update.aantalRegels) regels, bijgewerkt op "
                    + SchoonTubeLogic.datumTekst(self.laatsteAdblockUpdate) + "."
            }
        }.resume()
    }

    // SponsorBlock heeft geen lokale lijst om bij te werken: de
    // segmenten komen live per video uit de openbare database.
    // "Verversen" controleert de verbinding en haalt de segmenten
    // voor de huidige video opnieuw op.
    func verversSponsorBlock() {
        guard !sponsorBezig,
              let url = SchoonTubeLogic.sponsorBlockURL(videoID: "dQw4w9WgXcQ") else {
            return
        }
        sponsorBezig = true
        sponsorStatus = "Verbinding met SponsorBlock controleren…"
        var verzoek = URLRequest(url: url)
        verzoek.timeoutInterval = 20
        URLSession.shared.dataTask(with: verzoek) { [weak self] _, reactie, fout in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.sponsorBezig = false
                if fout == nil, reactie is HTTPURLResponse {
                    self.laatsteSponsorControle = Date()
                    self.sponsorStatus = "Verbinding OK op "
                        + SchoonTubeLogic.datumTekst(self.laatsteSponsorControle)
                        + ". Segmenten voor de huidige video worden opnieuw opgehaald."
                    self.webView?.evaluateJavaScript(
                        "window.__schoonVerversSponsor && window.__schoonVerversSponsor();",
                        completionHandler: nil
                    )
                } else {
                    self.sponsorStatus = "Geen verbinding met SponsorBlock. "
                        + "Video's spelen gewoon door; alleen het overslaan "
                        + "van sponsor-stukken werkt even niet."
                }
            }
        }.resume()
    }

    func gaNaarStart() {
        if let url = URL(string: SchoonTubeLogic.startURL) {
            webView?.load(URLRequest(url: url))
        }
    }

    func gaNaarInvoer() {
        if let url = SchoonTubeLogic.urlVoorInvoer(adresTekst) {
            webView?.load(URLRequest(url: url))
        }
    }

    func terug() { webView?.goBack() }
    func vooruit() { webView?.goForward() }
    func herlaad() { webView?.reload() }

    func beeldInBeeld() {
        webView?.evaluateJavaScript(
            "var v=document.querySelector('video'); if(v && document.pictureInPictureEnabled){ v.requestPictureInPicture().catch(function(){}); }",
            completionHandler: nil
        )
    }
}

struct ContentView: View {
    @ObservedObject var model: AppModel
    @AppStorage("adblockAan") private var adblockAan = true
    @AppStorage("sponsorAan") private var sponsorAan = true
    @AppStorage("autoUpdateAan") private var autoUpdateAan = true
    @FocusState private var zoekVeldFocus: Bool
    @State private var toonInstellingen = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(action: { model.terug() }) {
                    Image(systemName: "chevron.left")
                }
                .disabled(!model.kanTerug)
                .help("Terug")
                .keyboardShortcut("[", modifiers: .command)

                Button(action: { model.vooruit() }) {
                    Image(systemName: "chevron.right")
                }
                .disabled(!model.kanVooruit)
                .help("Vooruit")
                .keyboardShortcut("]", modifiers: .command)

                Button(action: { model.herlaad() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Herladen")
                .keyboardShortcut("r", modifiers: .command)

                Button(action: { model.gaNaarStart() }) {
                    Image(systemName: "house")
                }
                .help("YouTube-startpagina")

                TextField("Zoek op YouTube of plak een YouTube-link", text: $model.adresTekst)
                    .textFieldStyle(.roundedBorder)
                    .focused($zoekVeldFocus)
                    .onSubmit { model.gaNaarInvoer() }
                    .keyboardShortcut("l", modifiers: .command)

                Toggle("Adblock", isOn: $adblockAan)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help("Reclames in de pagina blokkeren en video-reclames overslaan")

                Toggle("SponsorBlock", isOn: $sponsorAan)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help("Gesponsorde stukken in video's overslaan")

                Button(action: { model.beeldInBeeld() }) {
                    Image(systemName: "pip.enter")
                }
                .help("Beeld-in-beeld")

                Button(action: { toonInstellingen = true }) {
                    Image(systemName: "gearshape")
                }
                .help("Instellingen: adblock- en SponsorBlock-updates")
                .keyboardShortcut(",", modifiers: .command)
            }
            .padding(8)

            Divider()

            YouTubeWebView(model: model, adblockAan: adblockAan, sponsorAan: sponsorAan)
                .frame(minWidth: 900, minHeight: 560)

            Divider()

            HStack(spacing: 12) {
                if model.laadt {
                    ProgressView()
                        .controlSize(.small)
                    Text("Laden…")
                }
                Text("Reclames overgeslagen: \(model.reclamesOvergeslagen)")
                Text("Sponsor-stukken overgeslagen: \(model.sponsorsOvergeslagen)")
                Text("Detectiepopups weggehaald: \(model.popupsWeggehaald)")
                Spacer()
                Text("Adblock-regels: \(model.aantalRegels) · versie \(model.regelsVersie)")
                    .foregroundColor(.secondary)
            }
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .onAppear { model.startControle(autoAan: autoUpdateAan) }
        .sheet(isPresented: $toonInstellingen) {
            InstellingenView(
                model: model,
                adblockAan: $adblockAan,
                sponsorAan: $sponsorAan,
                autoUpdateAan: $autoUpdateAan
            )
        }
    }
}

struct InstellingenView: View {
    @ObservedObject var model: AppModel
    @Binding var adblockAan: Bool
    @Binding var sponsorAan: Bool
    @Binding var autoUpdateAan: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Instellingen")
                .font(.title2)
                .bold()

            GroupBox("Adblock") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Adblock aan", isOn: $adblockAan)
                    Text("Regels: \(model.aantalRegels) · versie \(model.regelsVersie)")
                    Text("Laatste update: \(SchoonTubeLogic.datumTekst(model.laatsteAdblockUpdate))")
                    Text(model.adblockStatus)
                        .foregroundColor(.secondary)
                    HStack {
                        Button("Werk adblock-regels nu bij") {
                            model.werkAdblockBij(handmatig: true)
                        }
                        .disabled(model.adblockBezig)
                        if model.adblockBezig {
                            ProgressView().controlSize(.small)
                        }
                    }
                    Text("Detectiepopups weggehaald deze sessie: \(model.popupsWeggehaald). "
                        + "Als YouTube meldt dat adblockers niet zijn toegestaan, "
                        + "haalt de app die melding weg en speelt de video door. "
                        + "De herkenning daarvan zit in dezelfde regels, dus een "
                        + "regels-update kan een YouTube-wijziging opvangen. "
                        + "Geen garantie: YouTube kan dit altijd veranderen.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("Nieuwe regels worden opgehaald uit de eigen SchoonTube-repo. "
                        + "Zonder internet blijven de oude regels gewoon werken.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            GroupBox("SponsorBlock") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("SponsorBlock aan", isOn: $sponsorAan)
                    Text("Laatste controle: \(SchoonTubeLogic.datumTekst(model.laatsteSponsorControle))")
                    Text(model.sponsorStatus)
                        .foregroundColor(.secondary)
                    HStack {
                        Button("Ververs SponsorBlock") {
                            model.verversSponsorBlock()
                        }
                        .disabled(model.sponsorBezig)
                        if model.sponsorBezig {
                            ProgressView().controlSize(.small)
                        }
                    }
                    Text("SponsorBlock heeft geen lijst in de app: de segmenten komen "
                        + "live per video uit de openbare database van sponsor.ajay.app. "
                        + "Verversen controleert de verbinding en haalt de segmenten "
                        + "voor de huidige video opnieuw op.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("Overgeslagen categorieën: "
                        + SchoonTubeLogic.sponsorCategorieNamen.map { $0.naam }.joined(separator: ", ")
                        + ".")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            GroupBox("Automatisch bijwerken") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Automatisch bijwerken bij starten", isOn: $autoUpdateAan)
                    Text("Standaard aan. De app controleert bij het starten hooguit "
                        + "één keer per dag of er nieuwe adblock-regels zijn. "
                        + "SponsorBlock is altijd live en hoeft niet bijgewerkt te worden.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            HStack {
                Spacer()
                Button("Sluiten") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}

struct YouTubeWebView: NSViewRepresentable {
    @ObservedObject var model: AppModel
    let adblockAan: Bool
    let sponsorAan: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuratie = WKWebViewConfiguration()
        configuratie.websiteDataStore = .default()
        configuratie.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuratie.mediaTypesRequiringUserActionForPlayback = []
        configuratie.allowsAirPlayForMediaPlayback = true

        let controller = configuratie.userContentController
        controller.add(context.coordinator, name: "schoon")
        let script = WKUserScript(
            source: Coordinator.injectieScript(
                adblockAan: adblockAan, sponsorAan: sponsorAan, css: model.regelsCSS,
                detectieJSON: Coordinator.detectieJSON(
                    selectoren: model.detectieSelectoren, teksten: model.detectieTeksten
                )
            ),
            // Zo vroeg mogelijk, zodat een reclame aan het begin van de
            // eerste video ook meteen herkend wordt en niet pas na het
            // laden van de hele pagina.
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        controller.addUserScript(script)

        // Adblock-regels (ingebouwd of laatst opgehaalde update)
        // compileren en toevoegen zodra ze klaar zijn.
        if adblockAan {
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: SchoonTubeLogic.regelLijstIdentifier(versie: model.regelsVersie),
                encodedContentRuleList: model.regelsJSON
            ) { lijst, _ in
                if let lijst = lijst {
                    DispatchQueue.main.async {
                        controller.add(lijst)
                    }
                }
            }
        }

        let webView = WKWebView(frame: .zero, configuration: configuratie)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent =
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"
        model.webView = webView
        context.coordinator.laatsteAdblock = adblockAan
        context.coordinator.laatsteSponsor = sponsorAan
        context.coordinator.laatsteRegelsVersie = model.regelsVersie
        context.coordinator.laatsteCSS = model.regelsCSS
        context.coordinator.laatsteDetectie = Coordinator.detectieJSON(
            selectoren: model.detectieSelectoren, teksten: model.detectieTeksten
        )
        if let url = URL(string: SchoonTubeLogic.startURL) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let coordinator = context.coordinator
        let detectie = Coordinator.detectieJSON(
            selectoren: model.detectieSelectoren, teksten: model.detectieTeksten
        )
        if coordinator.laatsteAdblock != adblockAan
            || coordinator.laatsteSponsor != sponsorAan
            || coordinator.laatsteCSS != model.regelsCSS
            || coordinator.laatsteDetectie != detectie {
            coordinator.laatsteSponsor = sponsorAan
            coordinator.laatsteCSS = model.regelsCSS
            coordinator.laatsteDetectie = detectie
            let js = "window.__schoonInstellingen && window.__schoonInstellingen("
                + "\(adblockAan), \(sponsorAan), \(Coordinator.jsTekst(model.regelsCSS)), "
                + "\(detectie));"
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
        // Nieuwe regels na een update, of adblock aan/uit: de
        // regel-lijst opnieuw zetten zonder de pagina te herladen.
        if coordinator.laatsteRegelsVersie != model.regelsVersie
            || coordinator.laatsteAdblock != adblockAan {
            coordinator.laatsteRegelsVersie = model.regelsVersie
            coordinator.laatsteAdblock = adblockAan
            let controller = webView.configuration.userContentController
            controller.removeAllContentRuleLists()
            if adblockAan {
                WKContentRuleListStore.default().compileContentRuleList(
                    forIdentifier: SchoonTubeLogic.regelLijstIdentifier(versie: model.regelsVersie),
                    encodedContentRuleList: model.regelsJSON
                ) { lijst, _ in
                    if let lijst = lijst {
                        DispatchQueue.main.async {
                            controller.add(lijst)
                        }
                    }
                }
            }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var model: AppModel?
        var laatsteAdblock = true
        var laatsteSponsor = true
        var laatsteRegelsVersie = ""
        var laatsteCSS = ""
        var laatsteDetectie = ""

        // Tekst veilig als JavaScript-string literal.
        static func jsTekst(_ tekst: String) -> String {
            if let data = try? JSONSerialization.data(withJSONObject: [tekst]),
               let json = String(data: data, encoding: .utf8),
               json.count >= 2 {
                return String(json.dropFirst().dropLast())
            }
            return "\"\""
        }

        // Herkenning van de detectiepopup als JSON-object voor de
        // pagina: {"selectoren": [...], "teksten": [...]}.
        static func detectieJSON(selectoren: [String], teksten: [String]) -> String {
            let object: [String: Any] = ["selectoren": selectoren, "teksten": teksten]
            if let data = try? JSONSerialization.data(withJSONObject: object),
               let json = String(data: data, encoding: .utf8) {
                return json
            }
            return "{\"selectoren\":[],\"teksten\":[]}"
        }

        init(model: AppModel) {
            self.model = model
        }

        // MARK: - Berichten uit de pagina

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard let tekst = message.body as? String else { return }
            DispatchQueue.main.async {
                if tekst == "reclame" {
                    self.model?.reclamesOvergeslagen += 1
                } else if tekst == "sponsor" {
                    self.model?.sponsorsOvergeslagen += 1
                } else if tekst == "detectie" {
                    self.model?.popupsWeggehaald += 1
                }
            }
        }

        // MARK: - Navigatie

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            if url.absoluteString == "about:blank" {
                decisionHandler(.allow)
                return
            }
            let isHoofdframe = navigationAction.targetFrame?.isMainFrame ?? true
            if isHoofdframe && !SchoonTubeLogic.magInAppLaden(url: url) {
                // Links naar buiten openen in de standaardbrowser.
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url {
                if SchoonTubeLogic.magInAppLaden(url: url) {
                    webView.load(URLRequest(url: url))
                } else {
                    NSWorkspace.shared.open(url)
                }
            }
            return nil
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            model?.laadt = true
            werkBalkBij(webView)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model?.laadt = false
            werkBalkBij(webView)
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: Error
        ) {
            model?.laadt = false
            werkBalkBij(webView)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            model?.laadt = false
            werkBalkBij(webView)
        }

        private func werkBalkBij(_ webView: WKWebView) {
            model?.kanTerug = webView.canGoBack
            model?.kanVooruit = webView.canGoForward
            if let url = webView.url, SchoonTubeLogic.isToegestaneHost(url.host) {
                model?.adresTekst = url.absoluteString
            }
        }

        // MARK: - Injectie in de pagina

        static func injectieScript(
            adblockAan: Bool, sponsorAan: Bool, css: String, detectieJSON: String
        ) -> String {
            return """
            (function() {
              if (window.__schoonActief) { return; }
              window.__schoonActief = true;
              var instellingen = { adblock: \(adblockAan), sponsor: \(sponsorAan) };
              var huidigeCSS = \(jsTekst(css));
              var detectie = \(detectieJSON);
              window.__schoonInstellingen = function(adblock, sponsor, css, nieuweDetectie) {
                instellingen.adblock = !!adblock;
                instellingen.sponsor = !!sponsor;
                if (typeof css === 'string' && css) { huidigeCSS = css; }
                if (nieuweDetectie && Array.isArray(nieuweDetectie.selectoren)
                    && Array.isArray(nieuweDetectie.teksten)) {
                  detectie = nieuweDetectie;
                }
                pasStijlToe();
              };

              function meld(soort) {
                try { window.webkit.messageHandlers.schoon.postMessage(soort); } catch (e) {}
              }

              var stijl = document.createElement('style');
              stijl.id = 'schoontube-stijl';
              function pasStijlToe() {
                stijl.textContent = instellingen.adblock ? huidigeCSS : '';
              }
              (document.head || document.documentElement).appendChild(stijl);
              pasStijlToe();

              function toast(tekst) {
                var el = document.getElementById('schoontube-toast');
                if (!el) {
                  el = document.createElement('div');
                  el.id = 'schoontube-toast';
                  el.style.cssText = 'position:fixed;left:16px;bottom:16px;z-index:99999;' +
                    'background:rgba(20,20,20,0.88);color:#fff;padding:8px 12px;' +
                    'border-radius:8px;font:13px -apple-system,sans-serif;pointer-events:none;';
                  (document.body || document.documentElement).appendChild(el);
                }
                el.textContent = tekst;
                el.style.opacity = '1';
                clearTimeout(el.__timer);
                el.__timer = setTimeout(function() { el.style.opacity = '0'; }, 2200);
              }

              // --- SponsorBlock ---
              var segmenten = [];
              var segmentenVoorVideo = null;
              var categorieen = ['sponsor','selfpromo','interaction','intro','outro','preview','music_offtopic'];

              function huidigeVideoID() {
                var m = location.pathname.match(/^\\/(?:shorts|live|embed|v)\\/([A-Za-z0-9_-]{11})/);
                if (m) { return m[1]; }
                var v = new URLSearchParams(location.search).get('v');
                return (v && /^[A-Za-z0-9_-]{11}$/.test(v)) ? v : null;
              }

              function haalSegmenten(videoID) {
                segmenten = [];
                segmentenVoorVideo = videoID;
                if (!videoID) { return; }
                var url = 'https://sponsor.ajay.app/api/skipSegments?videoID=' +
                  encodeURIComponent(videoID) +
                  '&categories=' + encodeURIComponent(JSON.stringify(categorieen));
                fetch(url).then(function(r) {
                  if (!r.ok) { return []; }
                  return r.json();
                }).then(function(data) {
                  if (segmentenVoorVideo !== videoID || !Array.isArray(data)) { return; }
                  segmenten = data.filter(function(s) {
                    return s && Array.isArray(s.segment) && s.segment.length === 2;
                  }).map(function(s) {
                    return { start: s.segment[0], einde: s.segment[1], categorie: s.category || '' };
                  });
                }).catch(function() {});
              }

              // Vanuit de instellingen: segmenten opnieuw ophalen.
              window.__schoonVerversSponsor = function() {
                segmenten = [];
                segmentenVoorVideo = null;
              };

              // --- Adblocker-detectiepopup weghalen ---
              // YouTube kan een melding tonen dat adblockers niet zijn
              // toegestaan en de video pauzeren of blokkeren. Herkenning
              // komt uit de bijwerkbare regels: selectoren wijzen direct
              // naar de melding, teksten herkennen een algemene dialoog
              // aan zijn inhoud. Eigen code; geen garantie, YouTube kan
              // dit altijd veranderen.
              var laatstePopupMelding = 0;

              function verwijderMetDialoog(element) {
                var dialoog = element.closest
                  ? element.closest('tp-yt-paper-dialog, [role="dialog"]')
                  : null;
                (dialoog || element).remove();
              }

              function verwerkDetectiePopup(video) {
                var gevonden = false;

                (detectie.selectoren || []).forEach(function(selector) {
                  var elementen;
                  try { elementen = document.querySelectorAll(selector); }
                  catch (e) { return; }
                  elementen.forEach(function(element) {
                    gevonden = true;
                    verwijderMetDialoog(element);
                  });
                });

                if (!gevonden && (detectie.teksten || []).length > 0) {
                  var dialogen = document.querySelectorAll(
                    'tp-yt-paper-dialog, ytd-popup-container [role="dialog"]');
                  dialogen.forEach(function(dialoog) {
                    var tekst = (dialoog.innerText || '').toLowerCase();
                    var raak = detectie.teksten.some(function(zoek) {
                      return zoek && tekst.indexOf(zoek) !== -1;
                    });
                    if (raak) {
                      gevonden = true;
                      dialoog.remove();
                    }
                  });
                }

                if (!gevonden) { return; }

                // Achtergrond en scroll-blokkade van de popup opruimen.
                document.querySelectorAll('tp-yt-iron-overlay-backdrop')
                  .forEach(function(achtergrond) { achtergrond.remove(); });
                if (document.documentElement) {
                  document.documentElement.style.overflow = '';
                }
                if (document.body) { document.body.style.overflow = ''; }

                if (video && video.paused) { video.play().catch(function(){}); }

                var nu = Date.now();
                if (nu - laatstePopupMelding > 2000) {
                  laatstePopupMelding = nu;
                  meld('detectie');
                  toast('Adblocker-melding weggehaald');
                }
              }

              // --- Reclames overslaan ---
              // Belangrijk bij reclame aan het begin: YouTube zet de
              // overslaan-knop vaak al in de pagina terwijl het aftellen
              // nog loopt; de knop is dan onzichtbaar en klikken doet
              // niets. Daarom telt alleen een echt zichtbare, klikbare
              // knop als overslaanbaar. In alle andere gevallen wordt
              // de reclame meteen gedempt, versneld en naar het einde
              // gesprongen, ook tijdens het aftellen.
              var reclameBezig = false;
              var zelfGedempt = false;
              var oudeSnelheid = 1;
              var laatsteSeek = 0;

              function zichtbaarEnKlikbaar(element) {
                if (!element || element.disabled) { return false; }
                if (element.getAttribute && element.getAttribute('aria-disabled') === 'true') {
                  return false;
                }
                var rect = element.getBoundingClientRect
                  ? element.getBoundingClientRect() : null;
                if (!rect || rect.width <= 0 || rect.height <= 0) { return false; }
                var stijl = window.getComputedStyle
                  ? window.getComputedStyle(element) : null;
                if (stijl && (stijl.display === 'none' || stijl.visibility === 'hidden'
                    || parseFloat(stijl.opacity || '1') === 0)) {
                  return false;
                }
                return true;
              }

              function reclameActief(speler) {
                if (!speler) { return false; }
                if (speler.classList.contains('ad-showing')
                    || speler.classList.contains('ad-interrupting')) {
                  return true;
                }
                // Vangnet als YouTube de klassenaam verandert: een
                // zichtbare aftel- of overslaan-balk in de speler.
                var balk = speler.querySelector(
                  '.ytp-ad-preview-container, .ytp-ad-skip-button-container');
                return zichtbaarEnKlikbaar(balk);
              }

              setInterval(function() {
                var video = document.querySelector('video');
                var speler = document.querySelector('.html5-video-player');
                var reclameSpeelt = reclameActief(speler);

                if (instellingen.adblock) {
                  // Sluitknop van overlay-reclame.
                  var sluit = document.querySelector('.ytp-ad-overlay-close-button');
                  if (sluit && zichtbaarEnKlikbaar(sluit)) { sluit.click(); }

                  verwerkDetectiePopup(video);

                  if (reclameSpeelt && video) {
                    if (!reclameBezig) {
                      oudeSnelheid = video.playbackRate || 1;
                      meld('reclame');
                      toast('Reclame overgeslagen');
                    }
                    reclameBezig = true;

                    // Altijd eerst dempen en versnellen, ook als de
                    // overslaan-knop er al staat maar nog aftelt.
                    if (!video.muted) { video.muted = true; zelfGedempt = true; }
                    if (video.playbackRate !== 16) { video.playbackRate = 16; }

                    var overslaan = document.querySelector(
                      '.ytp-skip-ad-button, .ytp-ad-skip-button, ' +
                      '.ytp-ad-skip-button-modern, ' +
                      '.ytp-ad-skip-button-container button');
                    if (zichtbaarEnKlikbaar(overslaan)) {
                      overslaan.click();
                    } else if (isFinite(video.duration) && video.duration > 0
                        && video.duration <= 300) {
                      // Nog niet overslaanbaar (aftellen of helemaal
                      // niet overslaanbaar): naar het einde springen.
                      // Hooguit twee keer per seconde proberen, zodat
                      // de speler niet in een laadlus vastloopt. De
                      // grens van 300 seconden voorkomt dat een lange
                      // echte video per ongeluk wordt overgeslagen als
                      // de reclame-markering ooit blijft hangen.
                      var nu = Date.now();
                      if (nu - laatsteSeek >= 500
                          && video.currentTime < video.duration - 0.3) {
                        laatsteSeek = nu;
                        try { video.currentTime = video.duration - 0.1; }
                        catch (e) {}
                      }
                    }
                  }
                }

                if (!reclameSpeelt) {
                  if (reclameBezig && video) {
                    video.playbackRate = oudeSnelheid;
                    if (zelfGedempt) { video.muted = false; zelfGedempt = false; }
                  }
                  reclameBezig = false;

                  // Sponsor-stukken overslaan in de echte video.
                  var videoID = huidigeVideoID();
                  if (videoID !== segmentenVoorVideo) { haalSegmenten(videoID); }
                  if (instellingen.sponsor && video && segmenten.length > 0 && !video.paused) {
                    for (var i = 0; i < segmenten.length; i++) {
                      var s = segmenten[i];
                      if (video.currentTime >= s.start && video.currentTime < s.einde - 0.4) {
                        video.currentTime = s.einde;
                        meld('sponsor');
                        toast('Sponsor-stuk overgeslagen');
                        break;
                      }
                    }
                  }
                }
              // Vier keer zo vaak controleren als eerst, zodat een
              // reclame aan het begin hooguit een tiende seconde
              // hoorbaar of zichtbaar is voordat hij gedempt wordt.
              }, 100);
            })();
            """
        }
    }
}

struct SchoonTubeApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("SchoonTube") {
            ContentView(model: model)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

SchoonTubeApp.main()
