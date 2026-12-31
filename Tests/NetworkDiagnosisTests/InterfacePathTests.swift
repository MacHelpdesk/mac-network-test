import Foundation
import Network
import Testing
@testable import NetworkDiagnosis

/// The interface this machine uses now; nil offline.
private func interfaceInUse() -> String? {
    let monitor = NWPathMonitor()
    monitor.start(queue: DispatchQueue(label: "InterfacePathTests"))
    defer { monitor.cancel() }
    for _ in 0..<20 where monitor.currentPath.availableInterfaces.isEmpty { usleep(50_000) }
    return monitor.currentPath.availableInterfaces.first?.name
}

struct InterfacePathTests {
    // spectra-scenario: network-in-use / Every measurement uses the chosen interface / the interface is found
    @Test(.enabled(if: interfaceInUse() != nil, "needs a network"))
    func `Finds the interface in use`() throws {
        let name = try #require(interfaceInUse())
        #expect(InterfacePath.find(name)?.name == name)
    }

    // spectra-scenario: network-in-use / Every measurement uses the chosen interface / TCP connections are bound
    @Test(.enabled(if: interfaceInUse() != nil, "needs a network"))
    func `TCP connections require the chosen interface`() throws {
        let name = try #require(interfaceInUse())
        let interface = try #require(InterfacePath.find(name))
        #expect(TCPProbe.parameters(interface: interface).requiredInterface == interface)
        #expect(TCPProbe.parameters(interface: nil).requiredInterface == nil)
    }

    @Test func `An interface that does not exist is not found`() {
        #expect(InterfacePath.find("nosuch0", timeout: 0.5) == nil)
    }
}
