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

    weak var webView: WKWebView?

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
    @FocusState private var zoekVeldFocus: Bool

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
                Spacer()
                Text("Alleen YouTube · inloggen kan in het venster")
                    .foregroundColor(.secondary)
            }
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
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
            source: Coordinator.injectieScript(adblockAan: adblockAan, sponsorAan: sponsorAan),
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
        controller.addUserScript(script)

        // Adblock-regels compileren en toevoegen zodra ze klaar zijn.
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "SchoonTubeAdblock",
            encodedContentRuleList: SchoonTubeLogic.adblockRegelsJSON
        ) { lijst, _ in
            if let lijst = lijst {
                DispatchQueue.main.async {
                    controller.add(lijst)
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
        if let url = URL(string: SchoonTubeLogic.startURL) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if context.coordinator.laatsteAdblock != adblockAan
            || context.coordinator.laatsteSponsor != sponsorAan {
            context.coordinator.laatsteAdblock = adblockAan
            context.coordinator.laatsteSponsor = sponsorAan
            let js = "window.__schoonInstellingen && window.__schoonInstellingen(\(adblockAan), \(sponsorAan));"
            webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var model: AppModel?
        var laatsteAdblock = true
        var laatsteSponsor = true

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

        static func injectieScript(adblockAan: Bool, sponsorAan: Bool) -> String {
            return """
            (function() {
              if (window.__schoonActief) { return; }
              window.__schoonActief = true;
              var instellingen = { adblock: \(adblockAan), sponsor: \(sponsorAan) };
              window.__schoonInstellingen = function(adblock, sponsor) {
                instellingen.adblock = !!adblock;
                instellingen.sponsor = !!sponsor;
                pasStijlToe();
              };

              function meld(soort) {
                try { window.webkit.messageHandlers.schoon.postMessage(soort); } catch (e) {}
              }

              var stijl = document.createElement('style');
              stijl.id = 'schoontube-stijl';
              function pasStijlToe() {
                stijl.textContent = instellingen.adblock
                  ? 'ytd-ad-slot-renderer, ytd-display-ad-renderer, ytd-in-feed-ad-layout-renderer,' +
                    'ytd-promoted-sparkles-web-renderer, ytd-promoted-video-renderer,' +
                    'ytd-banner-promo-renderer, ytd-statement-banner-renderer, #masthead-ad,' +
                    '.ytp-ad-overlay-container, .ytp-ad-text-overlay, ytd-companion-slot-renderer,' +
                    'ytd-action-companion-ad-renderer { display: none !important; }'
                  : '';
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
                  document.body.appendChild(el);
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

              // --- Reclames overslaan ---
              var reclameBezig = false;
              var zelfGedempt = false;

              setInterval(function() {
                var video = document.querySelector('video');
                var speler = document.querySelector('.html5-video-player');
                var reclameSpeelt = !!(speler && speler.classList.contains('ad-showing'));

                if (instellingen.adblock) {
                  // Sluitknop van overlay-reclame.
                  var sluit = document.querySelector('.ytp-ad-overlay-close-button');
                  if (sluit) { sluit.click(); }

                  // Melding dat adblockers niet zijn toegestaan weghalen
                  // en de video weer laten spelen.
                  var melding = document.querySelector('ytd-enforcement-message-view-model');
                  if (melding) {
                    var dialoog = melding.closest('tp-yt-paper-dialog');
                    if (dialoog) { dialoog.remove(); } else { melding.remove(); }
                    if (video && video.paused) { video.play().catch(function(){}); }
                  }

                  if (reclameSpeelt && video) {
                    var overslaan = document.querySelector(
                      '.ytp-skip-ad-button, .ytp-ad-skip-button, .ytp-ad-skip-button-modern');
                    if (overslaan) {
                      overslaan.click();
                      if (!reclameBezig) { meld('reclame'); toast('Reclame overgeslagen'); }
                      reclameBezig = true;
                    } else if (isFinite(video.duration) && video.duration > 0) {
                      // Niet-overslaanbare reclame: dempen, versnellen en
                      // naar het einde springen.
                      if (!video.muted) { video.muted = true; zelfGedempt = true; }
                      video.playbackRate = 16;
                      if (video.currentTime < video.duration - 0.3) {
                        video.currentTime = video.duration - 0.1;
                      }
                      if (!reclameBezig) { meld('reclame'); toast('Reclame overgeslagen'); }
                      reclameBezig = true;
                    }
                  }
                }

                if (!reclameSpeelt) {
                  if (reclameBezig && video) {
                    video.playbackRate = 1;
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
              }, 400);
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
