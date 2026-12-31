import Foundation

@main
struct LogicTests {
    static var fouten = 0

    static func check(_ naam: String, _ voorwaarde: Bool) {
        if voorwaarde {
            print("OK  \(naam)")
        } else {
            print("FOUT \(naam)")
            fouten += 1
        }
    }

    static func main() {
        // Hosts
        check("youtube toegestaan", SchoonTubeLogic.isToegestaneHost("www.youtube.com"))
        check("googlevideo toegestaan", SchoonTubeLogic.isToegestaneHost("rr1---sn.googlevideo.com"))
        check("accounts toegestaan", SchoonTubeLogic.isToegestaneHost("accounts.google.com"))
        check("buitenstaander geweigerd", !SchoonTubeLogic.isToegestaneHost("voorbeeld.nl"))
        check("nep-youtube geweigerd", !SchoonTubeLogic.isToegestaneHost("youtube.com.voorbeeld.nl"))
        check("lege host geweigerd", !SchoonTubeLogic.isToegestaneHost(nil))

        // Video-id
        check(
            "watch-id",
            SchoonTubeLogic.videoID(uit: URL(string: "https://www.youtube.com/watch?v=dQw4w9WgXcQ")!)
                == "dQw4w9WgXcQ"
        )
        check(
            "youtu.be-id",
            SchoonTubeLogic.videoID(uit: URL(string: "https://youtu.be/dQw4w9WgXcQ")!)
                == "dQw4w9WgXcQ"
        )
        check(
            "shorts-id",
            SchoonTubeLogic.videoID(uit: URL(string: "https://www.youtube.com/shorts/dQw4w9WgXcQ")!)
                == "dQw4w9WgXcQ"
        )
        check(
            "geen id op startpagina",
            SchoonTubeLogic.videoID(uit: URL(string: "https://www.youtube.com")!) == nil
        )
        check(
            "te kort id geweigerd",
            SchoonTubeLogic.videoID(uit: URL(string: "https://www.youtube.com/watch?v=abc")!) == nil
        )

        // Invoer
        let zoek = SchoonTubeLogic.urlVoorInvoer("magic the gathering")
        check("zoektekst wordt zoekopdracht", zoek?.host == "www.youtube.com" && zoek?.path == "/results")
        let link = SchoonTubeLogic.urlVoorInvoer("https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        check("geplakte link blijft link", link?.host == "www.youtube.com" && link?.path == "/watch")
        check("lege invoer geeft nil", SchoonTubeLogic.urlVoorInvoer("   ") == nil)

        // Sponsor-segmenten
        let segmenten = [
            SchoonTubeLogic.Segment(start: 10, einde: 40, categorie: "sponsor"),
            SchoonTubeLogic.Segment(start: 100, einde: 110, categorie: "intro"),
        ]
        check("in segment overslaan", SchoonTubeLogic.overslaanTot(tijd: 20, segmenten: segmenten) == 40)
        check("buiten segment niets", SchoonTubeLogic.overslaanTot(tijd: 50, segmenten: segmenten) == nil)
        check(
            "bijna voorbij segment niet overslaan",
            SchoonTubeLogic.overslaanTot(tijd: 39.9, segmenten: segmenten) == nil
        )

        // SponsorBlock-URL
        let sb = SchoonTubeLogic.sponsorBlockURL(videoID: "dQw4w9WgXcQ")
        check("sponsorblock host", sb?.host == "sponsor.ajay.app")
        check("sponsorblock pad", sb?.path == "/api/skipSegments")

        // Adblock-regels zijn geldige JSON met een css-regel
        let data = Data(SchoonTubeLogic.adblockRegelsJSON.utf8)
        let object = try? JSONSerialization.jsonObject(with: data)
        let regels = object as? [[String: Any]]
        check("adblock-regels geldige JSON", regels != nil && (regels?.count ?? 0) >= 5)
        check("ingebouwde css verbergt reclame", SchoonTubeLogic.ingebouwdeCSS.contains("display: none"))
        check(
            "ingebouwde css verbergt beeld-overlay-reclame",
            SchoonTubeLogic.ingebouwdeCSS.contains(".ytp-ad-image-overlay")
        )
        check(
            "ingebouwde regelsversie is 1.3.0",
            SchoonTubeLogic.ingebouwdeRegelsVersie.contains("1.3.0")
        )
        check("update-url is eigen repo", SchoonTubeLogic.adblockUpdateURL.contains("evilwes/evilwes-schoontube"))

        // Adblock-update parsen
        let goed = """
        {"versie": "2027.01.01.1", "css": "ytd-ad-slot-renderer { display: none !important; }",
         "regels": [{"trigger": {"url-filter": "doubleclick\\\\.net"}, "action": {"type": "block"}}]}
        """
        let update = SchoonTubeLogic.parseAdblockUpdate(data: Data(goed.utf8))
        check("goede update wordt aanvaard", update?.versie == "2027.01.01.1" && update?.aantalRegels == 1)
        check("update-css overgenomen", update?.css.contains("ytd-ad-slot-renderer") == true)
        check("rommel-update geweigerd", SchoonTubeLogic.parseAdblockUpdate(data: Data("geen json".utf8)) == nil)
        let zonderRegels = #"{"versie": "x", "css": "a{}", "regels": []}"#
        check("lege regels geweigerd", SchoonTubeLogic.parseAdblockUpdate(data: Data(zonderRegels.utf8)) == nil)
        let fouteRegel = #"{"versie": "x", "css": "a{}", "regels": [{"iets": 1}]}"#
        check("regel zonder trigger geweigerd", SchoonTubeLogic.parseAdblockUpdate(data: Data(fouteRegel.utf8)) == nil)
        let scriptCSS = #"{"versie": "x", "css": "</style><script>1</script>", "regels": [{"trigger": {}, "action": {}}]}"#
        check("script in css geweigerd", SchoonTubeLogic.parseAdblockUpdate(data: Data(scriptCSS.utf8)) == nil)

        // Identifier en automatisch updaten
        check("identifier schoon", SchoonTubeLogic.regelLijstIdentifier(versie: "2026.12.31.1") == "SchoonTubeAdblock-202612311")
        let nu = Date(timeIntervalSince1970: 1_800_000_000)
        check("auto aan zonder eerdere update", SchoonTubeLogic.moetAutomatischUpdaten(aan: true, laatsteUpdate: nil, nu: nu))
        check("auto uit doet niets", !SchoonTubeLogic.moetAutomatischUpdaten(aan: false, laatsteUpdate: nil, nu: nu))
        check(
            "auto binnen een dag niet opnieuw",
            !SchoonTubeLogic.moetAutomatischUpdaten(aan: true, laatsteUpdate: nu.addingTimeInterval(-3600), nu: nu)
        )
        check(
            "auto na een dag wel opnieuw",
            SchoonTubeLogic.moetAutomatischUpdaten(aan: true, laatsteUpdate: nu.addingTimeInterval(-90000), nu: nu)
        )
        // Detectiepopup-herkenning in de regels
        check(
            "ingebouwde detectie-selector",
            SchoonTubeLogic.ingebouwdeDetectieSelectoren.contains("ytd-enforcement-message-view-model")
        )
        check(
            "oude update zonder detectie gebruikt ingebouwd",
            update?.detectieSelectoren == SchoonTubeLogic.ingebouwdeDetectieSelectoren
        )
        let metDetectie = """
        {"versie": "2027.01.02.1", "css": "a{}",
         "regels": [{"trigger": {}, "action": {}}],
         "detectie": {"selectoren": ["ytd-enforcement-message-view-model"],
                      "teksten": ["Ad Blockers Are Not Allowed"]}}
        """
        let detectieUpdate = SchoonTubeLogic.parseAdblockUpdate(data: Data(metDetectie.utf8))
        check("detectie uit update overgenomen", detectieUpdate?.detectieSelectoren.count == 1)
        check(
            "detectie-teksten naar kleine letters",
            detectieUpdate?.detectieTeksten == ["ad blockers are not allowed"]
        )
        let fouteDetectie = """
        {"versie": "x", "css": "a{}", "regels": [{"trigger": {}, "action": {}}],
         "detectie": {"selectoren": ["</script>"], "teksten": ["ad blocker"]}}
        """
        check(
            "onveilige detectie-selector geweigerd",
            SchoonTubeLogic.parseAdblockUpdate(data: Data(fouteDetectie.utf8)) == nil
        )
        let legeDetectie = """
        {"versie": "x", "css": "a{}", "regels": [{"trigger": {}, "action": {}}],
         "detectie": {"selectoren": [], "teksten": ["ad blocker"]}}
        """
        check(
            "lege detectie-lijst geweigerd",
            SchoonTubeLogic.parseAdblockUpdate(data: Data(legeDetectie.utf8)) == nil
        )
        check("datum nog nooit", SchoonTubeLogic.datumTekst(nil) == "nog nooit")
        check("sponsor-categorieën compleet", SchoonTubeLogic.sponsorCategorieNamen.count == SchoonTubeLogic.sponsorCategorieen.count)

        if fouten > 0 {
            print("\(fouten) test(s) gefaald")
            exit(1)
        }
        print("Alle logica-tests groen")
    }
}
