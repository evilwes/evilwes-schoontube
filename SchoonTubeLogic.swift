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
       "action": {"type": "css-display-none", "selector": "ytd-ad-slot-renderer, ytd-display-ad-renderer, ytd-in-feed-ad-layout-renderer, ytd-promoted-sparkles-web-renderer, ytd-promoted-video-renderer, ytd-banner-promo-renderer, ytd-statement-banner-renderer, #masthead-ad, .ytp-ad-overlay-container, .ytp-ad-text-overlay, ytd-companion-slot-renderer, ytd-action-companion-ad-renderer, ytd-watch-next-secondary-results-renderer ytd-ad-slot-renderer"}}
    ]
    """
}
