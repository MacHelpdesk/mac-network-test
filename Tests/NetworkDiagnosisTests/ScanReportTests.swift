import Testing
@testable import NetworkDiagnosis

// spec-example: network-scan / three networks ordered by signal
// spec-example: network-scan / empty scan
// spec-example: network-scan / note after the listing

struct ScanReportTests {
    @Test func `Three networks ordered by signal`() {
        let lines = ScanReport.lines([
            ScannedNetwork(rssiDBm: -67, noiseDBm: -95, channel: 36, band: "5 GHz"),
            ScannedNetwork(rssiDBm: -49, noiseDBm: 0, channel: 1, band: "2.4 GHz"),
            ScannedNetwork(rssiDBm: -59, noiseDBm: 0, channel: 6, band: "2.4 GHz"),
        ])
        let networkLines = Array(lines.dropLast())
        #expect(networkLines.count == 3)
        #expect(networkLines[0].contains("-49 dBm") && networkLines[0].contains("noise n/a"))
        #expect(networkLines[1].contains("-59 dBm") && networkLines[1].contains("noise n/a"))
        #expect(networkLines[2].contains("-67 dBm") && networkLines[2].contains("noise -95 dBm"))
        #expect(networkLines[2].contains("channel 36") && networkLines[2].contains("5 GHz"))
    }

    @Test func `An empty scan is one line`() {
        let lines = ScanReport.lines([])
        #expect(lines == [ScanReport.noNetworksLine])
    }

    @Test func `The listing ends with the note about names`() {
        let lines = ScanReport.lines([
            ScannedNetwork(rssiDBm: -50, noiseDBm: 0, channel: 1, band: "2.4 GHz"),
            ScannedNetwork(rssiDBm: -70, noiseDBm: 0, channel: 11, band: "2.4 GHz"),
        ])
        #expect(lines.count == 3)
        #expect(lines[2] == ScanReport.namesNote)
        #expect(lines[0].hasPrefix("    -50 dBm") && lines[1].hasPrefix("    -70 dBm"))
    }
}
