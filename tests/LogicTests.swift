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

        if fouten > 0 {
            print("\(fouten) test(s) gefaald")
            exit(1)
        }
        print("Alle logica-tests groen")
    }
}
