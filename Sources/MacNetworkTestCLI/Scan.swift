import ArgumentParser
import CoreWLAN
import NetworkDiagnosis

/// Lists nearby Wi-Fi networks without joining them. Reads signal, noise, channel and band only:
/// no name or BSSID is read, and nothing is written to a file.
struct Scan: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List nearby Wi-Fi networks by signal strength, without names (a few seconds)."
    )

    func run() throws {
        guard let iface = CWWiFiClient.shared().interface() else {
            throw CheckError(description: "no Wi-Fi interface on this Mac")
        }
        let found: Set<CWNetwork>
        do {
            found = try iface.scanForNetworks(withSSID: nil)
        } catch {
            throw CheckError(description: "the Wi-Fi scan failed: \(error.localizedDescription)")
        }
        let networks = found.map { network in
            ScannedNetwork(
                rssiDBm: network.rssiValue,
                noiseDBm: network.noiseMeasurement,
                channel: network.wlanChannel?.channelNumber ?? 0,
                band: bandName(network.wlanChannel?.channelBand)
            )
        }
        print("mac-network-test \(Version.current) — nearby Wi-Fi networks")
        ScanReport.lines(networks).forEach { print($0) }
    }
}

private func bandName(_ band: CWChannelBand?) -> String {
    switch band {
    case .band2GHz: "2.4 GHz"
    case .band5GHz: "5 GHz"
    case .band6GHz: "6 GHz"
    default: "unknown band"
    }
}
