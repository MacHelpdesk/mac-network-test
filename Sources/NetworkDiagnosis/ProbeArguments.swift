/// Arguments of the system commands. With an interface, each command is bound to it. Without one macOS
/// picks the way, as it does for other programs: binding would send the test past a VPN.
public enum ProbeArguments {
    /// Without an interface, the route of the host that is measured and not the default route: some VPNs
    /// leave the default route on the physical link and add more specific ones.
    public static func route(interface: String?) -> [String] {
        ["-n", "get"] + (interface.map { ["-ifscope", $0, "default"] } ?? [NetworkProbe.internetHost])
    }

    /// `seconds` ends the run when replies stop coming, so a dead host cannot stretch the test.
    public static func ping(host: String, count: Int, seconds: Int, interface: String?) -> [String] {
        ["-c", String(count), "-i", "0.2", "-t", String(seconds), "-q"] + (interface.map { ["-b", $0] } ?? []) + [host]
    }

    public static func speed(interface: String?) -> [String] {
        ["-c", "-s"] + (interface.map { ["-I", $0] } ?? [])
    }
}
