import Foundation

// Pure logica voor SchoonTube, zonder interface-imports,
// zodat de tests in de workflow dit bestand los kunnen compileren.

enum SchoonTubeLogic {

    static let startURL = "https://www.youtube.com"

    // Hosts die in het venster zelf mogen laden: YouTube, inloggen bij
    // Google en de servers waar de video's en plaatjes vandaan komen.
    static let toegestaneHostSuffixen: [String] = [
        "youtube.com",
        "youtube-nocookie.com",
        "youtu.be",
        "accounts.google.com",
        "accounts.youtube.com",
        "google.com",
        "gstatic.com",
        "googleapis.com",
        "ytimg.com",
        "googlevideo.com",
        "ggpht.com",
    ]

    static func isToegestaneHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased(), !host.isEmpty else { return false }
        return toegestaneHostSuffixen.contains { suffix in
            host == suffix || host.hasSuffix("." + suffix)
        }
    }

    // Alleen hoofdframe-navigatie naar YouTube/Google blijft in de app.
    // Andere links openen in de standaardbrowser van Wesley.
    static func magInAppLaden(url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return false
        }
        return isToegestaneHost(url.host)
    }

    // Video-id uit de vormen die YouTube gebruikt:
    // youtube.com/watch?v=ID, youtu.be/ID, youtube.com/shorts/ID,
    // youtube.com/live/ID en youtube.com/embed/ID.
    static func videoID(uit url: URL) -> String? {
        guard isToegestaneHost(url.host) else { return nil }
        let padDelen = url.pathComponents.filter { $0 != "/" }

        if url.host?.lowercased() == "youtu.be" || url.host?.lowercased() == "www.youtu.be" {
            return geldigVideoID(padDelen.first)
        }

        if let eerste = padDelen.first,
           ["shorts", "live", "embed", "v"].contains(eerste),
           padDelen.count >= 2 {
            return geldigVideoID(padDelen[1])
        }

        if let componenten = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let v = componenten.queryItems?.first(where: { $0.name == "v" })?.value {
            return geldigVideoID(v)
        }

        return nil
    }

    static func geldigVideoID(_ kandidaat: String?) -> String? {
        guard let id = kandidaat, id.count == 11 else { return nil }
        let toegestaan = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        guard id.unicodeScalars.allSatisfy({ toegestaan.contains($0) }) else { return nil }
        return id
    }

    // Zoektekst wordt een YouTube-zoekopdracht; een geplakte YouTube-link
    // wordt direct geopend.
    static func urlVoorInvoer(_ invoer: String) -> URL? {
        let tekst = invoer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tekst.isEmpty else { return nil }

        if tekst.hasPrefix("https://") || tekst.hasPrefix("http://"),
           let url = URL(string: tekst), magInAppLaden(url: url) {
            return url
        }
        if tekst.contains("youtube.com") || tekst.contains("youtu.be"),
           let url = URL(string: "https://" + tekst), magInAppLaden(url: url) {
            return url
        }

        var componenten = URLComponents()
        componenten.scheme = "https"
        componenten.host = "www.youtube.com"
        componenten.path = "/results"
        componenten.queryItems = [URLQueryItem(name: "search_query", value: tekst)]
        return componenten.url
    }

    // SponsorBlock-segment: [start, einde] in seconden.
    struct Segment: Equatable {
        let start: Double
        let einde: Double
        let categorie: String
    }

    // Geeft het einde terug als de huidige tijd in een segment valt
    // dat overgeslagen mag worden, anders nil. Een segment dat al
    // bijna voorbij is wordt niet meer overgeslagen, tegen gehaper.
    static func overslaanTot(tijd: Double, segmenten: [Segment]) -> Double? {
        for segment in segmenten {
            if tijd >= segment.start && tijd < segment.einde - 0.4 {
                return segment.einde
            }
        }
        return nil
    }

    static let sponsorCategorieen = [
        "sponsor", "selfpromo", "interaction", "intro", "outro", "preview", "music_offtopic",
    ]

    static func sponsorBlockURL(videoID: String) -> URL? {
        var componenten = URLComponents()
        componenten.scheme = "https"
        componenten.host = "sponsor.ajay.app"
        componenten.path = "/api/skipSegments"
        let categorieenJSON = "[" + sponsorCategorieen.map { "\"\($0)\"" }.joined(separator: ",") + "]"
        componenten.queryItems = [
            URLQueryItem(name: "videoID", value: videoID),
            URLQueryItem(name: "categories", value: categorieenJSON),
        ]
        return componenten.url
    }

    // Adblock-regels voor WKContentRuleList. Dit blokkeert bekende
    // advertentieservers en verbergt reclame-elementen in de pagina.
    // Video-reclames komen van dezelfde servers als de video zelf en
    // worden daarom in de pagina overgeslagen, niet hier geblokkeerd.
    static let adblockRegelsJSON = """
    [
      {"trigger": {"url-filter": "doubleclick\\\\.net"}, "action": {"type": "block"}},
      {"trigger": {"url-filter": "googlesyndication\\\\.com"}, "action": {"type": "block"}},
      {"trigger": {"url-filter": "googleadservices\\\\.com"}, "action": {"type": "block"}},
      {"trigger": {"url-filter": "googletagservices\\\\.com"}, "action": {"type": "block"}},
      {"trigger": {"url-filter": "google-analytics\\\\.com"}, "action": {"type": "block"}},
      {"trigger": {"url-filter": "pagead2\\\\.googlesyndication"}, "action": {"type": "block"}},
      {"trigger": {"url-filter": ".*", "if-domain": ["*youtube.com"]},
       "action": {"type": "css-display-none", "selector": "ytd-ad-slot-renderer, ytd-display-ad-renderer, ytd-in-feed-ad-layout-renderer, ytd-promoted-sparkles-web-renderer, ytd-promoted-sparkles-text-search-renderer, ytd-promoted-video-renderer, ytd-compact-promoted-video-renderer, ytd-search-pyv-renderer, ytd-banner-promo-renderer, ytd-statement-banner-renderer, ytd-mealbar-promo-renderer, #masthead-ad, .ytp-ad-overlay-container, .ytp-ad-text-overlay, .ytp-ad-image-overlay, ytd-companion-slot-renderer, ytd-action-companion-ad-renderer, ytd-watch-next-secondary-results-renderer ytd-ad-slot-renderer, ytd-enforcement-message-view-model"}}
    ]
    """

    // Ingebouwde CSS die reclame-elementen verbergt. Een update kan
    // deze vervangen; zonder update of internet blijft dit werken.
    static let ingebouwdeCSS =
        "ytd-ad-slot-renderer, ytd-display-ad-renderer, ytd-in-feed-ad-layout-renderer, " +
        "ytd-promoted-sparkles-web-renderer, ytd-promoted-sparkles-text-search-renderer, " +
        "ytd-promoted-video-renderer, ytd-compact-promoted-video-renderer, " +
        "ytd-search-pyv-renderer, ytd-banner-promo-renderer, " +
        "ytd-statement-banner-renderer, ytd-mealbar-promo-renderer, #masthead-ad, " +
        ".ytp-ad-overlay-container, .ytp-ad-text-overlay, .ytp-ad-image-overlay, " +
        "ytd-companion-slot-renderer, ytd-action-companion-ad-renderer, " +
        "ytd-enforcement-message-view-model " +
        "{ display: none !important; }"

    static let ingebouwdeRegelsVersie = "ingebouwd (1.3.0)"
    static let ingebouwdAantalRegels = 7

    // Hier haalt de app nieuwe adblock-regels op. Dit bestand staat in
    // de eigen repo, zodat regels bijgewerkt kunnen worden zonder een
    // nieuwe appversie te bouwen.
    static let adblockUpdateURL =
        "https://raw.githubusercontent.com/evilwes/evilwes-schoontube/main/adblock-regels.json"

    // Herkenning van YouTube's adblocker-detectiepopup ("ad blockers
    // zijn niet toegestaan"). Selectoreren wijzen direct naar de
    // melding; teksten herkennen een algemene dialoog aan zijn inhoud.
    // Beide staan in het regelbestand, zodat een YouTube-wijziging
    // met een regels-update op te vangen is, zonder nieuwe appversie.
    // Eerlijk: geen garantie, YouTube kan dit altijd veranderen.
    static let ingebouwdeDetectieSelectoren: [String] = [
        "ytd-enforcement-message-view-model",
        "tp-yt-paper-dialog:has(ytd-enforcement-message-view-model)",
    ]

    static let ingebouwdeDetectieTeksten: [String] = [
        "ad blockers are not allowed",
        "ad blocker",
        "advertentieblokkers zijn niet toegestaan",
        "advertentieblokker",
        "turn off your ad blocker",
        "schakel je advertentieblokker uit",
        "allow youtube ads",
        "sta advertenties op youtube toe",
        "video playback is blocked",
        "het afspelen van video's is geblokkeerd",
        "unless youtube is allowlisted",
        "tenzij youtube is toegestaan",
    ]

    struct AdblockUpdate: Equatable {
        let versie: String
        let regelsJSON: String
        let css: String
        let aantalRegels: Int
        let detectieSelectoren: [String]
        let detectieTeksten: [String]
    }

    // Eén lijst uit het "detectie"-deel van het regelbestand streng
    // controleren: alleen korte, veilige teksten. Nil als er iets
    // niet klopt, zodat de hele update dan geweigerd wordt en de
    // oude regels blijven werken.
    static func parseDetectieLijst(_ waarde: Any?, maxLengte: Int) -> [String]? {
        guard let lijst = waarde as? [String],
              !lijst.isEmpty, lijst.count <= 50 else {
            return nil
        }
        let schoon = lijst.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard schoon.allSatisfy({
            !$0.isEmpty && $0.count <= maxLengte
                && !$0.contains("</") && !$0.contains("javascript:")
                && !$0.contains("{") && !$0.contains("}")
        }) else {
            return nil
        }
        return schoon
    }

    // Controleert een opgehaald regelbestand streng: alleen gebruiken
    // als versie, regels en css kloppen. Anders nil, en de app blijft
    // de oude regels gebruiken.
    static func parseAdblockUpdate(data: Data) -> AdblockUpdate? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let dict = object as? [String: Any],
              let versie = dict["versie"] as? String,
              !versie.trimmingCharacters(in: .whitespaces).isEmpty,
              versie.count <= 40,
              let regels = dict["regels"] as? [[String: Any]],
              !regels.isEmpty, regels.count <= 500,
              regels.allSatisfy({ $0["trigger"] is [String: Any] && $0["action"] is [String: Any] }),
              let css = dict["css"] as? String,
              !css.isEmpty, css.count <= 20000,
              !css.contains("</"), !css.contains("javascript:"),
              let regelsData = try? JSONSerialization.data(withJSONObject: regels),
              let regelsJSON = String(data: regelsData, encoding: .utf8) else {
            return nil
        }

        // "detectie" is optioneel, zodat oude regelbestanden blijven
        // werken met de ingebouwde herkenning. Staat het er wel, dan
        // moet het helemaal kloppen, anders wordt de update geweigerd.
        var detectieSelectoren = ingebouwdeDetectieSelectoren
        var detectieTeksten = ingebouwdeDetectieTeksten
        if let detectie = dict["detectie"] {
            guard let detectieDict = detectie as? [String: Any],
                  let selectoren = parseDetectieLijst(detectieDict["selectoren"], maxLengte: 200),
                  let teksten = parseDetectieLijst(detectieDict["teksten"], maxLengte: 120) else {
                return nil
            }
            detectieSelectoren = selectoren
            detectieTeksten = teksten.map { $0.lowercased() }
        }

        return AdblockUpdate(
            versie: versie, regelsJSON: regelsJSON, css: css, aantalRegels: regels.count,
            detectieSelectoren: detectieSelectoren, detectieTeksten: detectieTeksten
        )
    }

    // Identifier voor WKContentRuleListStore; alleen letters, cijfers
    // en streepjes, zodat een nieuwe versie echt opnieuw compileert.
    static func regelLijstIdentifier(versie: String) -> String {
        let schoon = versie.unicodeScalars.filter {
            CharacterSet.alphanumerics.contains($0)
        }
        let suffix = String(String.UnicodeScalarView(schoon))
        return "SchoonTubeAdblock-" + (suffix.isEmpty ? "standaard" : suffix)
    }

    // Automatisch bijwerken bij starten: alleen als de optie aan staat
    // en de laatste geslaagde update minstens een dag geleden is
    // (of er nog nooit een was). Zo start de app snel en wordt de
    // server niet bij elke start bevraagd.
    static func moetAutomatischUpdaten(aan: Bool, laatsteUpdate: Date?, nu: Date) -> Bool {
        guard aan else { return false }
        guard let laatste = laatsteUpdate else { return true }
        return nu.timeIntervalSince(laatste) >= 24 * 60 * 60
    }

    static func datumTekst(_ datum: Date?) -> String {
        guard let datum = datum else { return "nog nooit" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "nl_NL")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: datum)
    }

    // Nederlandse namen van de SponsorBlock-categorieën die de app
    // overslaat, voor in het instellingenscherm.
    static let sponsorCategorieNamen: [(code: String, naam: String)] = [
        ("sponsor", "Gesponsorde stukken"),
        ("selfpromo", "Zelfpromotie"),
        ("interaction", "Oproepen om te liken/abonneren"),
        ("intro", "Intro's"),
        ("outro", "Outro's en eindschermen"),
        ("preview", "Vooruitblikken/recaps"),
        ("music_offtopic", "Niet-muziek in muziekvideo's"),
    ]
}
