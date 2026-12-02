// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Reads which host folders a Colima VM shares with its guest (VERI-3): the running guest's
/// mount table, and the mounts the VM is configured with. Command output is untrusted text. It
/// is parsed, never run, and every path shown has its control, format and separator characters
/// made visible. The home folder is shown as "~".
public enum HostMountInventory {
    /// The result of a host-share check.
    public struct Check: Sendable, Equatable {
        public enum Outcome: Sendable, Equatable {
            /// The guest mounts no host folder, and the VM is configured with none.
            case noneShared
            /// The guest mounts host folders, or the VM is configured to.
            case shared
            /// The check could not tell.
            case unknown
        }

        public let outcome: Outcome
        public let text: String
    }

    struct Share {
        let guestPath: String
        let source: String
        let fileSystem: String
        let mode: String
    }

    struct ConfiguredShare: Decodable {
        let location: String
        let mountPoint: String?
    }

    /// The file systems Colima uses to share host folders with its guest.
    static let shareFileSystems: Set<String> = ["virtiofs", "9p", "fuse.sshfs", "sshfs"]

    public static func check(socket: String) async throws -> Check {
        try Task.checkCancellation()
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let selected = "the selected Docker socket " + displayed(tilde(socket, home: home))
        guard let profile = profile(for: socket, home: home) else {
            return Check(outcome: .unknown, text: "Host shares unknown for \(selected): only the nexus and "
                         + "default Colima profiles can be inspected.")
        }
        let prefix = "Colima \(profile) host shares"
        func unknown(_ reason: String) -> Check {
            Check(outcome: .unknown, text: prefix + " unknown: " + reason + ".")
        }
        let socketPath = home + "/.colima/" + profile + "/docker.sock"
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: socketPath),
              attributes[.type] as? FileAttributeType == .typeSocket else {
            return unknown("the profile's socket is absent or is not a Unix socket")
        }
        guard let colima = binary(named: "colima"), let lima = binary(named: "limactl") else {
            return unknown("the Colima or Lima command-line tool is not installed")
        }
        var environment = ["HOME": home, "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"]
        do {
            let table = try await BoundedProcess.run(
                executable: colima,
                arguments: ["ssh", "--profile", profile, "--", "/usr/bin/cat", "/proc/self/mountinfo"],
                input: Data(), timeout: 6, environment: environment)
            guard table.status == 0, let shares = parseMounts(table.stdout) else {
                return unknown("the running guest's mount table could not be read")
            }
            environment["LIMA_HOME"] = home + "/.colima/_lima"
            let instance = profile == "default" ? "colima" : "colima-" + profile
            let mapping = try await BoundedProcess.run(
                executable: lima, arguments: ["list", "--format", "{{json .Config.Mounts}}", instance],
                input: Data(), timeout: 4, environment: environment)
            let configured = mapping.status == 0 ? parseConfigured(mapping.stdout) : nil
            return decide(shares: shares, configured: configured, home: home, prefix: prefix)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return unknown("the bounded check did not complete")
        }
    }

    /// What the guest's mounts and the VM's configured mounts (nil when unreadable) add up to.
    /// None only when both are known to be empty.
    static func decide(shares: [Share], configured: [ConfiguredShare]?, home: String, prefix: String) -> Check {
        if !shares.isEmpty {
            let rows = format(shares, configured: configured ?? [], home: home, prefix: prefix)
            return Check(outcome: .shared, text: rows)
        }
        guard let configured else {
            return Check(outcome: .unknown, text: prefix + " unknown: the guest mounts none, but the VM's configured "
                         + "mounts could not be read.")
        }
        guard configured.isEmpty else {
            let rows = configured.map { share in
                "configured host " + displayed(tilde(expand(share.location, home: home), home: home))
            }
            return Check(outcome: .shared,
                         text: prefix + ": configured but not mounted now:\n" + rows.joined(separator: "\n"))
        }
        return Check(outcome: .noneShared, text: prefix + ": none. The running guest mounts no virtiofs, 9p or SSHFS "
                     + "folder, and the VM is configured with no mounts.")
    }

    static func profile(for socket: String, home: String) -> String? {
        let path = socket.hasPrefix("unix://") ? String(socket.dropFirst(7)) : socket
        return ["nexus", "default"].first { path == "\(home)/.colima/\($0)/docker.sock" }
    }

    private static func binary(named name: String) -> URL? {
        ["/opt/homebrew/bin/", "/usr/local/bin/"].map { $0 + name }
            .first(where: FileManager.default.isExecutableFile(atPath:)).map { URL(fileURLWithPath: $0) }
    }

    // Linux mountinfo has six required fields, zero or more optional fields, then a hyphen,
    // the file system type, the mount source and file-system options. Every row must have that
    // shape. Only share rows are read further, so rows such as Docker's nsfs network namespaces,
    // whose root field is not a path, are accepted and skipped.
    static func parseMounts(_ data: Data) -> [Share]? {
        guard let raw = String(data: data, encoding: .utf8), raw.hasSuffix("\n") else {
            return nil
        }
        var shares: [Share] = []
        var foundRoot = false
        for line in raw.split(separator: "\n") {
            let fields = line.split(separator: " ")
            guard let divider = fields.firstIndex(of: "-"), divider >= 6, fields.count == divider + 4,
                  UInt64(fields[0]) != nil, UInt64(fields[1]) != nil, fields[4].first == "/" else {
                return nil
            }
            let device = fields[2].split(separator: ":", omittingEmptySubsequences: false)
            guard device.count == 2, device.allSatisfy({ UInt64($0) != nil }) else {
                return nil
            }
            if fields[4] == "/" {
                foundRoot = true
            }
            let fileSystem = String(fields[divider + 1])
            guard shareFileSystems.contains(fileSystem) else {
                continue
            }
            guard fields[3].first == "/" else {
                return nil
            }
            let options = fields[5].split(separator: ",")
            let superOptions = fields[divider + 3].split(separator: ",")
            let mode: String
            if options.contains("ro") || superOptions.contains("ro") {
                mode = "read-only"
            } else if options.contains("rw") && superOptions.contains("rw") {
                mode = "read-write"
            } else {
                mode = "access unknown"
            }
            shares.append(Share(guestPath: unescape(fields[4]), source: unescape(fields[divider + 2]),
                                fileSystem: fileSystem, mode: mode))
        }
        return foundRoot ? shares : nil
    }

    /// The VM's configured mounts from `limactl list --format '{{json .Config.Mounts}}'`. JSON null
    /// means none; anything unreadable gives nil.
    static func parseConfigured(_ data: Data) -> [ConfiguredShare]? {
        // `try?` would flatten JSON null into "unreadable", so decode explicitly.
        do {
            return try JSONDecoder().decode([ConfiguredShare]?.self, from: data) ?? []
        } catch {
            return nil
        }
    }

    /// Decodes the kernel's three-digit octal escapes (space, tab, newline, backslash) in one pass,
    /// so an escaped backslash followed by digits stays literal.
    static func unescape(_ value: Substring) -> String {
        let input = Array(value.utf8)
        let octal = UInt8(ascii: "0")...UInt8(ascii: "7")
        var output: [UInt8] = []
        var index = 0
        while index < input.count {
            if input[index] == UInt8(ascii: "\\"), index + 3 < input.count,
               input[(index + 1)...(index + 3)].allSatisfy(octal.contains) {
                let value = input[(index + 1)...(index + 3)].reduce(0) { $0 * 8 + Int($1 - UInt8(ascii: "0")) }
                if value <= 255 {
                    output.append(UInt8(value))
                    index += 4
                    continue
                }
            }
            output.append(input[index])
            index += 1
        }
        return String(decoding: output, as: UTF8.self)
    }

    /// Quotes `text` and writes every control, format, line or paragraph separator character as
    /// \u{…}, so a path cannot fake a new line or reorder what is shown around it.
    static func displayed(_ text: String) -> String {
        var shown = "\""
        for scalar in text.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                shown += "\\u{" + String(scalar.value, radix: 16, uppercase: true) + "}"
            default:
                if scalar == "\"" || scalar == "\\" {
                    shown += "\\"
                }
                shown.unicodeScalars.append(scalar)
            }
        }
        return shown + "\""
    }

    /// `text` with the home folder written as "~" wherever it appears as a whole path (followed by
    /// "/" or the end), so the account name is not shown: "/Users/a/x", "unix:///Users/a/x" and an
    /// SSHFS source ":/Users/a/x" all become "~/x" forms. "/Users/ab" is left alone.
    static func tilde(_ text: String, home: String) -> String {
        guard home.count > 1 else {
            return text
        }
        var shown = ""
        var rest = Substring(text)
        while let found = rest.range(of: home) {
            let after = rest[found.upperBound...]
            if after.isEmpty || after.first == "/" {
                shown += rest[..<found.lowerBound] + "~"
            } else {
                shown += rest[..<found.upperBound]
            }
            rest = after
        }
        return shown + rest
    }

    static func expand(_ path: String, home: String) -> String {
        if path == "~" {
            return home
        }
        return path.hasPrefix("~/") ? home + path.dropFirst() : path
    }

    static func format(_ shares: [Share], configured: [ConfiguredShare], home: String, prefix: String) -> String {
        let rows = shares.sorted { $0.guestPath < $1.guestPath }.map { share in
            let mappings = configured.filter { config in
                let target = config.mountPoint.flatMap { $0.isEmpty ? nil : $0 } ?? config.location
                return !config.location.isEmpty && expand(target, home: home) == share.guestPath
            }
            // Colima may map a host folder to another guest path. Do not guess a host path from
            // a virtiofs tag or a mount point without exactly one known mapping.
            let host: String
            if mappings.count == 1 {
                host = "configured host " + displayed(tilde(expand(mappings[0].location, home: home), home: home))
            } else {
                host = "host path unknown, source " + displayed(tilde(share.source, home: home))
            }
            return displayed(tilde(share.guestPath, home: home)) + " (guest), " + host + " · " + share.mode
                + " · " + share.fileSystem
        }
        return prefix + ":\n" + rows.joined(separator: "\n")
    }
}
