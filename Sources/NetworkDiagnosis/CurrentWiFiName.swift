import Foundation

/// The name of the Wi-Fi network an interface is on, from `system_profiler SPAirPortDataType -json`.
/// CoreWLAN and `ipconfig` hide the name from a process without Location Services; this output does not
/// (measured on macOS 27.4). JSON keys, unlike the plain output, do not follow the system language.
/// The name reveals location: show it in a terminal, never write it to a file.
public enum CurrentWiFiName {
    public enum Reading: Equatable, Sendable {
        case name(String)
        case notConnected
        /// Connected, but macOS withheld the name.
        case hidden
        case unreadable
    }

    public enum Continuity: Equatable, Sendable {
        case same, changed
        /// At least one of the names could not be read.
        case unknown
    }

    public static func parse(_ json: String, interface: String) -> Reading {
        guard let report = try? JSONDecoder().decode(Report.self, from: Data(json.utf8)),
              let entry = report.sections.flatMap({ $0.interfaces ?? [] }).first(where: { $0.name == interface })
        else { return .unreadable }
        guard let network = entry.current else { return .notConnected }
        guard let name = network.name, !name.isEmpty, name != "<redacted>" else { return .hidden }
        return .name(name)
    }

    /// Whether measurements taken between two readings belong to one network.
    public static func continuity(before: Reading, after: Reading) -> Continuity {
        let withheld: [Reading] = [.hidden, .unreadable]
        if withheld.contains(before) || withheld.contains(after) { return .unknown }
        return before == after ? .same : .changed
    }

    private struct Report: Decodable {
        let sections: [Section]
        enum CodingKeys: String, CodingKey { case sections = "SPAirPortDataType" }
    }

    private struct Section: Decodable {
        let interfaces: [Interface]?
        enum CodingKeys: String, CodingKey { case interfaces = "spairport_airport_interfaces" }
    }

    private struct Interface: Decodable {
        let name: String
        let current: Network?
        enum CodingKeys: String, CodingKey {
            case name = "_name"
            case current = "spairport_current_network_information"
        }
    }

    private struct Network: Decodable {
        let name: String?
        enum CodingKeys: String, CodingKey { case name = "_name" }
    }
}
