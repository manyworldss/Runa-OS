import Foundation

/// The ways a ticket ends up on a calendar without the word "flight" in it:
/// "AA 1234 MCO to MIA", "JetBlue: Orlando to New York", "Greyhound to Atlanta",
/// "Check in: Hampton Inn". Runa can't help anyone get ready for a trip it doesn't know
/// about (the owner, Dec 26).
///
/// One sign is rarely enough. "Delta interview" has an airline in it, "AS 309" looks like a
/// flight and is a class, and "DEN - MIA" is a football game, so each needs a second one.
enum Tickets {
    struct Ticket: Equatable {
        var to: String?
        var from: String?
        /// Whether it says you're going away by itself. A drive or a local train doesn't.
        var isLong = true
        /// "MCO-MIA" with nothing else could be two teams. It counts once the way back is there too.
        var needsReturn = false
        var isHome = false
    }

    // MARK: Reading a title

    private static let arrow = #"(?:\s+to\s+|\s*(?:→|->|–>|➔|➝|>|✈️?)\s*)"#
    private static let number = #"\b(?:[A-Z]{2}|[A-Z]\d|\d[A-Z]) ?\d{2,4}\b"#

    private static let notATicket = #"\b(interview|session|project|exam|quiz|homework|hw|webinar|game|match|vs|career|recruit(?:er|ing)?|internship|essay|report|paper|presentation|case study|adopt(?:ion)?|movie|show|musical|play|points|miles|card|bill|payment|pay)\b"#

    /// Names nobody uses for anything else.
    private static let airlines = #"jet ?blue|allegiant|avelo|ryan ?air|easy ?jet|lufthansa|klm|icelandair|west ?jet|air canada|air france|aer lingus|aeromexico|avianca|copa airlines|volaris|vueling|wizz ?air|sun country|porter airlines|british airways|virgin atlantic|qantas|(?:american|delta|united|spirit|frontier|southwest|alaska|hawaiian|breeze|turkish|singapore|qatar|cape) (?:air ?lines|air ?ways|air)"#
    /// These are also a sorority, a mood, a state.
    private static let airlinesAndMore = #"american|delta|united|spirit|frontier|southwest|alaska|hawaiian|breeze|emirates|qatar"#
    /// Long-distance by themselves.
    private static let coaches = #"greyhound|flix ?bus|mega ?bus|red ?coach|trailways|our ?bus|vamoose|jefferson lines|peter pan(?: bus)?|national express|amtrak|acela|eurostar|via rail|tgv"#
    /// Fast trains people also take to work.
    private static let localTrains = #"brightline|metrolink|lirr|nj transit|caltrain"#

    static func read(_ title: String, isPlace: (String) -> Bool = { _ in false }) -> Ticket? {
        let low = title.lowercased()
        // Most titles are settled here, before anything slower looks at them.
        let hasRoute = low.contains(" to ") || low.unicodeScalars.contains(where: { "→>➔➝✈-–—/".unicodeScalars.contains($0) })
        let hasNumber = low.contains(where: \.isNumber)
        let isSaid = ["flight", "depart", "drive", "driving", "road", "head", "leav", "going", "travel", "back"].contains(where: low.contains)
        guard hasRoute || hasNumber || isSaid, !matches(notATicket, low) else { return nil }
        func known(_ name: String?) -> Bool { name.map { cities.contains($0.lowercased()) || isPlace($0) } ?? false }


        // Two airports: the clearest sign there is.
        if hasRoute, let pair = airports(in: title) {
            let isSure = (pair.isArrow && matches(#"^\W*[a-z]{3}\W{0,4}(?:to)?\W{0,4}[a-z]{3}\b[\s\d:.,()]*(?:am|pm)?$"#, low)) || matches(#"\b(flight|fly|flying)\b|✈"#, low) || matches(number, title)
                || matches(#"\b(?:"# + airlines + "|" + airlinesAndMore + #")\b"#, low)
            return Ticket(to: pair.to, from: pair.from, needsReturn: !isSure)
        }

        // Two cities and a plane, or two cities and "flight".
        if hasRoute, let (from, to) = cityPair(in: title, isPlace: isPlace) {
            return Ticket(to: to, from: from, needsReturn: !matches(#"\b(?:flight|fly|flying|"# + airlines + "|" + airlinesAndMore + "|" + coaches + #")\b|✈|→|->|–>|➔|➝"#, low))
        }
        // "Atlanta flight", "ATL flight 7 AM".
        lazy var untimed = title.replacingOccurrences(of: #"(?i)[\s,@]+(?:at\s+)?\d{1,2}(?::\d{2})?\s*(?:am|pm)$"#, with: "", options: .regularExpression)
        if low.contains("flight"), let name = capture(#"(?i)^(?:my )?(.+?) flight$"#, in: untimed, group: 1), let to = city(name) ?? (known(name) ? name : nil) { return Ticket(to: to) }
        // "Depart MCO 7:05 AM".
        if low.hasPrefix("depart"), let from = capture(#"^(?:Depart|Departs|Departing|Departure|DEPART|depart):?\s+(?:from\s+)?([A-Z]{3})\b"#, in: title, group: 1).flatMap(city) { return Ticket(from: from) }

        // An airline, with a flight number or a route.
        if hasRoute || hasNumber, matches(#"\b(?:"# + airlines + #")\b"#, low) {
            let route = route(in: title, after: airlines)
            if route.to != nil || matches(#"\b(?:"# + airlines + #")\b\D{0,12}\b\d{2,4}\b"#, low) { return Ticket(to: route.to, from: route.from) }
        }
        if hasRoute || hasNumber, matches(#"^(?:"# + airlinesAndMore + #")\b"#, low) {
            let route = route(in: title, after: airlinesAndMore)
            // "Alaska 2027" is a plan, not a flight.
            let isNumbered = matches(#"^(?:"# + airlinesAndMore + #")\s+(?:flight\s+)?(?:[a-z]{2} ?|[a-z]\d ?)?(?!20[2-4]\d$)\d{2,4}$"#, low)
            if isNumbered || (known(route.to) && (known(route.from) || matches(number, title))) { return Ticket(to: known(route.to) ? route.to : nil, from: route.from) }
        }
        // A flight number and nothing else, for the ones that aren't also a class.
        if hasNumber, matches(#"^(?:[Bb]oarding\s+)?(?:(?:AA|DL|UA) ?\d{4}|(?:WN|B6|NK|F9|G4|MX|U2) ?\d{2,4})$"#, title) { return Ticket() }

        // A coach or a long-distance train.
        for (names, isLong) in [(coaches, true), (localTrains, false)] where (hasRoute || hasNumber) && matches(#"\b(?:"# + names + #")\b"#, low) {
            let route = route(in: title, after: names)
            if route.to != nil { return Ticket(to: route.to, from: route.from, isLong: isLong) }
            if isLong, matches(#"\b(?:"# + names + #")\b.*\b(?:\d{2,4}|bus|train)\b"#, low) { return Ticket() }
        }

        guard isSaid else { return nil }
        // A long drive. There has to be a way back on another day, or it's just a drive.
        if matches(#"^(?:drive|driving|head|heading|travel|going)\s+(?:back|home|back home)$|^back (?:home|from)\b"#, low) { return Ticket(isLong: false, isHome: true) }
        if let to = capture(#"(?i)^(?:drive|driving|road ?trip|head|heading|leave|leaving|going|travel(?:l?ing)?)\s+(?:back\s+)?(?:down\s+|up\s+|out\s+)?(?:to|for)\s+(.+)$"#, in: title, group: 1).flatMap(EventNeeds.place), known(to) {
            return Ticket(to: to, isLong: false, isHome: matches(#"\bback\b"#, low))
        }
        return nil
    }

    /// "JetBlue: Orlando to New York", "Greyhound to Atlanta".
    private static func route(in title: String, after names: String) -> (to: String?, from: String?) {
        let start = #"(?i)\b(?:"# + names + #")\b(?:\s+(?:bus|train|flight))?(?:\s+[a-z0-9]{0,2} ?\d{2,4})?\s*[:\-–,|]?\s*"#
        if let to = capture(start + #"(?:from\s+)?(.+?)"# + arrow + #"(.+)$"#, in: title, group: 2) {
            return (EventNeeds.place(to), capture(start + #"(?:from\s+)?(.+?)"# + arrow + #"(.+)$"#, in: title, group: 1).flatMap(EventNeeds.place))
        }
        return (capture(start + #"to\s+(.+)$"#, in: title, group: 1).flatMap(EventNeeds.place), nil)
    }

    /// "Orlando ✈️ Atlanta", "Orlando to Atlanta flight", "Greyhound Orlando-Atlanta". Both have to be places.
    private static func cityPair(in title: String, isPlace: (String) -> Bool) -> (from: String, to: String)? {
        let names = #"(?i)^(?:(?:flight|"# + airlines + "|" + airlinesAndMore + "|" + coaches + #")\b[:\s]*)?(?:from\s+)?"#
        for between in [arrow, #"\s*[-–—]\s*"#] {
            guard let from = capture(names + "(.+?)" + between + "(.+)$", in: title, group: 1).flatMap(EventNeeds.place),
                  let to = capture(names + "(.+?)" + between + "(.+)$", in: title, group: 2).flatMap(EventNeeds.place) else { continue }
            if [from, to].allSatisfy({ cities.contains($0.lowercased()) || isPlace($0) }), from.lowercased() != to.lowercased() { return (from, to) }
        }
        return nil
    }

    private static func airports(in title: String) -> (from: String, to: String, isArrow: Bool)? {
        // Capitals anywhere, or small letters when that's all there is ("mco to mia").
        for (pattern, isArrow) in [
            (#"\b([A-Z]{3})"# + arrow + #"([A-Z]{3})\b"#, true), (#"\b([A-Z]{3})\s*[-–—/]\s*([A-Z]{3})\b"#, false),
            (#"(?i)^(?:flight:?\s+)?([a-z]{3})"# + arrow + #"([a-z]{3})$"#, true),
        ] {
            if let from = capture(pattern, in: title, group: 1).flatMap(city), let to = capture(pattern, in: title, group: 2).flatMap(city), from != to {
                return (from, to, isArrow)
            }
        }
        return nil
    }

    /// The city an airport code stands for: "MIA" is Miami.
    static func city(_ code: String) -> String? { code.count == 3 ? airportCities[code.uppercased()] : nil }

    // MARK: Somewhere to stay

    static let hotels = #"\b(hotel|motel|hostel|resort|airbnb|vrbo|inn|lodge|marriott|hilton|hyatt|sheraton|westin|courtyard|fairfield|doubletree|embassy suites|homewood suites|residence inn|springhill suites|la quinta|best western|motel 6|super 8|days inn|wyndham|radisson|comfort suites|staybridge)\b"#

    /// "Check in: Hampton Inn", "Airbnb check-in". Not a flight's, or a dentist's.
    static func isCheckIn(_ title: String) -> Bool { matches(#"\bcheck(?:ing)?[- ]?in\b"#, title.lowercased()) && matches(hotels, title.lowercased()) }
    static func isCheckOut(_ title: String) -> Bool { matches(#"\bcheck(?:ing)?[- ]?out\b"#, title.lowercased()) && matches(hotels, title.lowercased()) }

    /// "Hampton Inn Miami" is in Miami. Never the first word: a nice hotel isn't in Nice.
    static func cityNamed(in title: String) -> String? {
        airportCities.values.filter { city in
            title.range(of: city).map { $0.lowerBound != title.startIndex && (title[$0.upperBound...].first.map { !$0.isLetter } ?? true) } ?? false
        }.max { $0.count < $1.count }
    }

    // MARK: Airports

    private static let cities = Set(airportCities.values.map { $0.lowercased() })

    /// The busiest airports, by the city people would say. Left out: SUN and ACT, which on a
    /// calendar mean Sunday and the test.
    private static let airportCities: [String: String] = {
        var found: [String: String] = [:]
        for (city, codes) in [
            // Florida first: it's where this started.
            "Orlando": "MCO SFB", "Miami": "MIA", "Fort Lauderdale": "FLL", "West Palm Beach": "PBI", "Tampa": "TPA", "St. Pete": "PIE",
            "Jacksonville": "JAX", "Daytona Beach": "DAB", "Fort Myers": "RSW", "Sarasota": "SRQ", "Tallahassee": "TLH", "Pensacola": "PNS",
            "Key West": "EYW", "Gainesville": "GNV", "Melbourne, Florida": "MLB", "Destin": "VPS",
            "Atlanta": "ATL", "Savannah": "SAV", "Charleston": "CHS", "Charlotte": "CLT", "Raleigh": "RDU", "Greensboro": "GSO", "Asheville": "AVL",
            "Greenville": "GSP", "Columbia": "CAE", "Myrtle Beach": "MYR", "Nashville": "BNA", "Memphis": "MEM", "Knoxville": "TYS", "Chattanooga": "CHA",
            "Birmingham": "BHM", "Huntsville": "HSV", "Mobile": "MOB", "New Orleans": "MSY", "Baton Rouge": "BTR", "Jackson": "JAN", "Little Rock": "LIT",
            "Louisville": "SDF", "Lexington": "LEX", "Richmond": "RIC", "Norfolk": "ORF", "Washington": "DCA IAD", "Baltimore": "BWI",
            "Philadelphia": "PHL", "Pittsburgh": "PIT", "Harrisburg": "MDT", "Newark": "EWR", "New York": "JFK LGA", "Long Island": "ISP",
            "Albany": "ALB", "Buffalo": "BUF", "Rochester": "ROC", "Syracuse": "SYR", "Boston": "BOS", "Providence": "PVD", "Hartford": "BDL",
            "Manchester, New Hampshire": "MHT", "Burlington": "BTV", "Portland, Maine": "PWM",
            "Chicago": "ORD MDW", "Detroit": "DTW", "Grand Rapids": "GRR", "Cleveland": "CLE", "Columbus": "CMH", "Cincinnati": "CVG", "Dayton": "DAY",
            "Indianapolis": "IND", "Milwaukee": "MKE", "Madison": "MSN", "Minneapolis": "MSP", "Des Moines": "DSM", "Omaha": "OMA", "St. Louis": "STL",
            "Kansas City": "MCI", "Wichita": "ICT", "Tulsa": "TUL", "Oklahoma City": "OKC", "Fargo": "FAR", "Sioux Falls": "FSD",
            "Dallas": "DFW DAL", "Houston": "IAH HOU", "Austin": "AUS", "San Antonio": "SAT", "El Paso": "ELP", "Lubbock": "LBB",
            "Denver": "DEN", "Colorado Springs": "COS", "Aspen": "ASE", "Salt Lake City": "SLC", "Boise": "BOI", "Bozeman": "BZN", "Jackson Hole": "JAC",
            "Albuquerque": "ABQ", "Santa Fe": "SAF", "Phoenix": "PHX", "Tucson": "TUS", "Prescott": "PRC", "Las Vegas": "LAS", "Reno": "RNO",
            "Los Angeles": "LAX", "Burbank": "BUR", "Long Beach": "LGB", "Orange County": "SNA", "Ontario, California": "ONT", "Palm Springs": "PSP",
            "San Diego": "SAN", "Santa Barbara": "SBA", "San Francisco": "SFO", "Oakland": "OAK", "San Jose": "SJC", "Sacramento": "SMF", "Fresno": "FAT",
            "Seattle": "SEA", "Spokane": "GEG", "Portland": "PDX", "Eugene": "EUG", "Anchorage": "ANC", "Fairbanks": "FAI",
            "Honolulu": "HNL", "Maui": "OGG", "Kona": "KOA", "Kauai": "LIH", "San Juan": "SJU",
            "Toronto": "YYZ YTZ", "Montreal": "YUL", "Vancouver": "YVR", "Calgary": "YYC", "Ottawa": "YOW", "Halifax": "YHZ",
            "Mexico City": "MEX", "Cancun": "CUN", "Cabo": "SJD", "Puerto Vallarta": "PVR", "Guadalajara": "GDL", "Tulum": "TQO",
            "Nassau": "NAS", "Montego Bay": "MBJ", "Kingston": "KIN", "Punta Cana": "PUJ", "Santo Domingo": "SDQ", "Aruba": "AUA", "Port-au-Prince": "PAP",
            "Havana": "HAV", "Barbados": "BGI", "Port of Spain": "POS", "San José, Costa Rica": "SJO", "Liberia": "LIR", "Panama City": "PTY",
            "Bogotá": "BOG", "Medellín": "MDE", "Cartagena": "CTG", "Lima": "LIM", "Quito": "UIO", "São Paulo": "GRU", "Rio de Janeiro": "GIG",
            "Buenos Aires": "EZE AEP", "Santiago": "SCL",
            "London": "LHR LGW STN LTN LCY", "Manchester": "MAN", "Edinburgh": "EDI", "Glasgow": "GLA", "Dublin": "DUB", "Paris": "CDG ORY",
            "Nice": "NCE", "Amsterdam": "AMS", "Brussels": "BRU", "Frankfurt": "FRA", "Munich": "MUC", "Berlin": "BER", "Hamburg": "HAM", "Zurich": "ZRH",
            "Geneva": "GVA", "Vienna": "VIE", "Prague": "PRG", "Budapest": "BUD", "Warsaw": "WAW", "Copenhagen": "CPH", "Stockholm": "ARN", "Oslo": "OSL",
            "Helsinki": "HEL", "Reykjavik": "KEF", "Madrid": "MAD", "Barcelona": "BCN", "Lisbon": "LIS", "Porto": "OPO", "Rome": "FCO", "Milan": "MXP LIN",
            "Venice": "VCE", "Naples": "NAP", "Athens": "ATH", "Istanbul": "IST SAW",
            "Dubai": "DXB", "Abu Dhabi": "AUH", "Doha": "DOH", "Tel Aviv": "TLV", "Cairo": "CAI", "Casablanca": "CMN", "Lagos": "LOS", "Accra": "ACC",
            "Nairobi": "NBO", "Addis Ababa": "ADD", "Johannesburg": "JNB", "Cape Town": "CPT",
            "Delhi": "DEL", "Mumbai": "BOM", "Bangalore": "BLR", "Bangkok": "BKK", "Singapore": "SIN", "Kuala Lumpur": "KUL", "Bali": "DPS", "Manila": "MNL",
            "Hong Kong": "HKG", "Taipei": "TPE", "Shanghai": "PVG SHA", "Beijing": "PEK PKX", "Seoul": "ICN GMP", "Tokyo": "HND NRT", "Osaka": "KIX",
            "Sydney": "SYD", "Melbourne": "MEL", "Brisbane": "BNE", "Auckland": "AKL",
        ] { for code in codes.split(separator: " ") { found[String(code)] = city } }
        return found
    }()

    // MARK: Patterns

    private static func matches(_ pattern: String, _ text: String) -> Bool { EventNeeds.matches(pattern, text) }
    private static func capture(_ pattern: String, in text: String, group: Int) -> String? { EventNeeds.capture(pattern, in: text, group: group) }
}
