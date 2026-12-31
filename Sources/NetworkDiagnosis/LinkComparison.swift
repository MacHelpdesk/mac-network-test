/// Step 7 of the README: the same measurements over the cable and over Wi-Fi, side by side.
public enum LinkComparison {
    public struct Link: Equatable, Sendable {
        public let title: String
        public let kind: LinkKind
        /// Compared only, never printed.
        public let gateway: String?
        /// nil when it could not be judged.
        public let trouble: Trouble?
        /// The internet host answered no pings, so `trouble` comes from the connections alone.
        public let pingsBlocked: Bool
        /// One per row of the table; nil when it was not measured.
        public let cells: [String?]

        public init(
            title: String, kind: LinkKind, gateway: String?, trouble: Trouble?, pingsBlocked: Bool = false, cells: [String?]
        ) {
            self.title = title
            self.kind = kind
            self.gateway = gateway
            self.trouble = trouble
            self.pingsBlocked = pingsBlocked
            self.cells = cells
        }
    }

    public enum Trouble: Equatable, Sendable {
        case none
        case onLink
        case pastGateway
        /// The pings and connections do not show where it starts, or disagree about it.
        case unplaced
    }

    /// Where a link's trouble starts, from its pings and its new connections: some networks answer pings
    /// and still drop connections. nil when the pings were not read, or when this Mac fails on its own.
    public static func trouble(hops: HopVerdict?, tcp: TCPVerdict) -> Trouble? {
        guard let hops, tcp != .thisMac else { return nil }
        let fromPings: Trouble = switch hops {
        // Pings that the network blocks say nothing, so the connections decide.
        case .healthy, .gatewayDeprioritizesICMP, .internetUnmeasurable: .none
        case .localCongestion: .onLink
        case .upstreamProblem: .pastGateway
        case .gatewayUnmeasurable: .unplaced
        }
        let fromConnections: Trouble = switch tcp {
        case .healthy, .thisMac: .none
        case .localLink: .onLink
        case .pastGateway: .pastGateway
        case .gatewayUnmeasurable: .unplaced
        }
        switch (fromPings, fromConnections) {
        case (let place, .none), (.none, let place): return place
        case (let place, .unplaced), (.unplaced, let place): return place
        case (let one, let other): return one == other ? one : .unplaced
        }
    }

    /// nil unless there is exactly one wired link and one Wi-Fi and both could be judged.
    public static func conclusion(_ links: [Link]) -> String? {
        guard links.count == 2,
              let wired = links.first(where: { $0.kind == .wired }), let onWired = wired.trouble,
              let wiFi = links.first(where: { $0.kind == .wiFi }), let onWiFi = wiFi.trouble
        else { return nil }
        let sameGateway = wired.gateway == wiFi.gateway
        let reading = switch (onWired, onWiFi) {
        case (.none, .none) where wired.pingsBlocked || wiFi.pingsBlocked:
            "new connections get through on both links; no internet pings came back on "
                + (wired.pingsBlocked && wiFi.pingsBlocked ? "either" : wired.pingsBlocked ? "the wired link" : "the Wi-Fi")
                + ", so loss and latency could not be judged there"
        case (.none, .none): "neither link has trouble with pings or new connections; what is left to compare is the speed"
        case (_, .none): only("the wired link", onWired) + unjudged("the Wi-Fi", wiFi)
        case (.none, _): only("the Wi-Fi", onWiFi) + unjudged("the wired link", wired)
        case _ where !sameGateway:
            "both links have trouble although they use different gateways: "
                + "look at what they may still share, such as the line behind both gateways or this Mac"
        default: "both links have trouble: look first at what they share, such as the router or the line behind it"
        }
        let bothInTrouble = onWired != .none && onWiFi != .none
        return sameGateway || bothInTrouble ? reading : reading
            + ". The two use different gateways, so they may be different lines, and a difference may come from there"
    }

    /// The link without trouble was judged by its connections alone when it blocks pings.
    private static func unjudged(_ link: String, _ measured: Link) -> String {
        measured.pingsBlocked
            ? ". No internet pings came back on \(link), so only its new connections were judged" : ""
    }

    private static func only(_ link: String, _ trouble: Trouble) -> String {
        let place = switch trouble {
        case .none: ""
        case .onLink: ", and it starts before its gateway"
        case .pastGateway: ", and it starts past its gateway"
        case .unplaced: "; its pings and connections do not show where it starts"
        }
        return "only \(link) has trouble\(place). The links were measured one after the other: "
            + "run again to see whether it stays that way"
    }

    public static func table(rows: [String], links: [Link]) -> [String] {
        let columns = [[""] + rows] + links.map { link in
            [link.title] + rows.indices.map { $0 < link.cells.count ? link.cells[$0] ?? "-" : "-" }
        }
        let widths = columns.map { $0.map(\.count).max() ?? 0 }
        return (0...rows.count).map { row in
            let cells = zip(columns, widths).map { column, width in
                column[row] + String(repeating: " ", count: width - column[row].count)
            }
            // The first column stands a little apart from the values.
            let line = cells[0] + "   " + cells.dropFirst().joined(separator: "  ")
            return String(line.reversed().drop { $0 == " " }.reversed())
        }
    }
}
