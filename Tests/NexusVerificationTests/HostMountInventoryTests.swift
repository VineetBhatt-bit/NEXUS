// Copyright (c) 2026 Vineet Bhatt
//
// Host-share inventory tests (VERI-3). Unit tests of the parser and formatter on fixed mount
// tables; nothing reaches Colima or Docker except the opt-in live test.
import Foundation
import XCTest
@testable import NexusVerification

final class HostMountInventoryTests: XCTestCase {
    private let home = "/Users/tester"
    private let rootRow = "26 1 253:1 / / rw,relatime shared:1 - ext4 /dev/root "
        + "rw,discard,errors=remount-ro,commit=30\n"

    private func shares(_ rows: [String]) throws -> [HostMountInventory.Share] {
        try XCTUnwrap(HostMountInventory.parseMounts(Data((rootRow + rows.map { $0 + "\n" }.joined()).utf8)))
    }

    func testAGuestTableWithoutSharesAndAnEmptyConfigurationMeanNone() throws {
        XCTAssertTrue(try shares(["97 26 253:17 /docker /var/lib/docker rw,relatime shared:171 - ext4 /dev/vdb1 rw"])
            .isEmpty)
        XCTAssertEqual(HostMountInventory.parseConfigured(Data("null\n".utf8))?.count, 0, "JSON null: no mounts")
        XCTAssertEqual(HostMountInventory.parseConfigured(Data("[]".utf8))?.count, 0)
        let one = HostMountInventory.parseConfigured(Data(#"[{"location":"~","writable":false}]"#.utf8))
        XCTAssertEqual(one?.map(\.location), ["~"])
        XCTAssertNil(HostMountInventory.parseConfigured(Data("not json".utf8)), "Unreadable is not none")
        XCTAssertNil(HostMountInventory.parseConfigured(Data()))
    }

    func testIncompleteOrMalformedInventoryStaysUnknown() {
        let noRoot = "40 26 0:74 / /mnt/example rw - virtiofs mount0 rw\n"
        let shareWithoutPathRoot = rootRow + "41 26 0:75 net:[1] /mnt/example rw - virtiofs mount0 rw\n"
        for malformed in ["", "\n", noRoot, String(rootRow.dropLast()), rootRow + "broken\n",
                          rootRow.replacingOccurrences(of: "253:1", with: "not-a-device"), shareWithoutPathRoot] {
            XCTAssertNil(HostMountInventory.parseMounts(Data(malformed.utf8)), malformed.debugDescription)
        }
        XCTAssertNil(HostMountInventory.parseMounts(Data([0xFF, 0x0A])))
    }

    func testDockerNetworkNamespaceRowsDoNotSpoilTheTable() throws {
        // A running container's network namespace appears as an nsfs row whose root is not a path.
        let namespace = "1201 30 0:4 net:[4026532290] /run/docker/netns/0a1b2c3d4e5f rw shared:600 - nsfs nsfs rw"
        XCTAssertTrue(try shares([namespace]).isEmpty)
        let share = "60 26 0:31 / /Users/tester rw - virtiofs mount0 rw"
        XCTAssertEqual(try shares([namespace, share]).map(\.guestPath), ["/Users/tester"])
    }

    func testEscapesAreDecodedInOnePass() {
        let cases: [(String, String)] = [
            (#"/a\040b"#, "/a b"), (#"/a\011b"#, "/a\tb"), (#"/a\012b"#, "/a\nb"), (#"/a\134b"#, #"/a\b"#),
            (#"/a\134011"#, #"/a\011"#), (#"/a\134134"#, #"/a\134"#), (#"/a\0401"#, "/a 1"),
            (#"/a\999"#, #"/a\999"#), (#"/a\777"#, #"/a\777"#), (#"/a\12"#, #"/a\12"#), (#"/a\"#, #"/a\"#),
        ]
        for (escaped, plain) in cases {
            XCTAssertEqual(HostMountInventory.unescape(Substring(escaped)), plain, escaped)
        }
    }

    func testObservedPathsModesAndConfigMapping() throws {
        let found = try shares([
            #"60 26 0:31 / /mnt/My\040Project rw,nosuid - virtiofs mount0 rw"#,
            #"61 26 0:32 / /exports ro,relatime - 9p mount1 rw,trans=virtio"#,
            #"62 26 0:33 / /ssh rw - fuse.sshfs :/Users/tester/Research ro"#,
            #"63 26 0:34 / /mnt/literal\134040 rw - virtiofs mount3 defaults"#,
        ])
        XCTAssertEqual(found.map(\.mode), ["read-write", "read-only", "read-only", "access unknown"])
        XCTAssertEqual(found.map(\.guestPath), ["/mnt/My Project", "/exports", "/ssh", #"/mnt/literal\040"#])
        let config = try JSONDecoder().decode([HostMountInventory.ConfiguredShare].self, from:
            Data(#"[{"location":"~/Source Code","mountPoint":"/mnt/My Project"},{"location":"/exports"}]"#.utf8))
        let report = HostMountInventory.format(found, configured: config, home: home, prefix: "Profile")
        XCTAssertTrue(report.contains(#""/mnt/My Project" (guest), configured host "~/Source Code" · read-write"#))
        XCTAssertTrue(report.contains(#""/exports" (guest), configured host "/exports" · read-only"#))
        XCTAssertTrue(report.contains(#"host path unknown, source ":~/Research""#),
                      "The home folder is shown as ~ inside an SSHFS source too")
        XCTAssertFalse(report.contains("/Users/tester"), "The account name is never shown")
        XCTAssertTrue(report.contains(#""/mnt/literal\\040""#), "A literal backslash is escaped when shown")
    }

    func testControlFormatAndSeparatorCharactersAreMadeVisible() throws {
        let row = #"65 26 0:31 / /mnt/a\012b rw - virtiofs mount0 rw"#
        let found = try shares([row])
        XCTAssertEqual(found[0].guestPath, "/mnt/a\nb")
        let config = ["/one", "/two"].map { HostMountInventory.ConfiguredShare(location: $0, mountPoint: "/mnt/a\nb") }
        let report = HostMountInventory.format(found, configured: config, home: home, prefix: "Profile")
        XCTAssertTrue(report.contains("host path unknown"), "Two mappings: no guess")
        XCTAssertTrue(report.contains(#""/mnt/a\u{A}b""#))
        XCTAssertEqual(report.components(separatedBy: "\n").count, 2)
        let tricky = "/x\u{202E}gpj.exe\u{85}\u{2028}\u{0}\u{7F}"
        XCTAssertEqual(HostMountInventory.displayed(tricky), #""/x\u{202E}gpj.exe\u{85}\u{2028}\u{0}\u{7F}""#)
        XCTAssertEqual(HostMountInventory.displayed(#"say "hi" \ here"#), #""say \"hi\" \\ here""#)
    }

    func testTheHomeFolderIsShownAsATilde() throws {
        XCTAssertEqual(HostMountInventory.tilde("/Users/tester", home: home), "~")
        XCTAssertEqual(HostMountInventory.tilde("/Users/tester/Code", home: home), "~/Code")
        XCTAssertEqual(HostMountInventory.tilde("/Users/testerx/Code", home: home), "/Users/testerx/Code")
        XCTAssertEqual(HostMountInventory.tilde("unix:///Users/tester/.colima/nexus/docker.sock", home: home),
                       "unix://~/.colima/nexus/docker.sock")
        XCTAssertEqual(HostMountInventory.tilde("host:/Users/tester/a and /Users/tester", home: home), "host:~/a and ~")
        XCTAssertEqual(HostMountInventory.tilde("/Users/tester/x", home: "/"), "/Users/tester/x", "No root as home")
        let found = try shares(["60 26 0:31 / /Users/tester rw - virtiofs mount0 rw"])
        let config = [HostMountInventory.ConfiguredShare(location: "~", mountPoint: nil)]
        let report = HostMountInventory.format(found, configured: config, home: home, prefix: "Profile")
        XCTAssertEqual(report, "Profile:\n\"~\" (guest), configured host \"~\" · read-write · virtiofs")
    }

    func testNoneRequiresBothTheGuestAndTheConfigurationToBeEmpty() throws {
        let share = try shares(["60 26 0:31 / /Users/tester rw - virtiofs mount0 rw"])
        let home = [HostMountInventory.ConfiguredShare(location: "~", mountPoint: nil)]
        func outcome(_ found: [HostMountInventory.Share], _ configured: [HostMountInventory.ConfiguredShare]?)
            -> HostMountInventory.Check.Outcome {
            HostMountInventory.decide(shares: found, configured: configured, home: self.home, prefix: "P").outcome
        }
        XCTAssertEqual(outcome([], []), .noneShared)
        XCTAssertEqual(outcome([], nil), .unknown, "Mounted none, but the configuration is unreadable")
        XCTAssertEqual(outcome([], home), .shared, "Configured but not mounted now still counts")
        XCTAssertEqual(outcome(share, nil), .shared)
        XCTAssertEqual(outcome(share, []), .shared)
        let configuredOnly = HostMountInventory.decide(shares: [], configured: home, home: self.home, prefix: "P")
        XCTAssertEqual(configuredOnly.text, "P: configured but not mounted now:\nconfigured host \"~\"")
    }

    func testOnlyTheDedicatedVMMustShareNothing() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let docker = URL(fileURLWithPath: "/opt/homebrew/bin/docker")
        let nexus = DockerRuntime(executable: docker, socket: home + "/.colima/nexus/docker.sock")
        XCTAssertTrue(nexus.requiresNoHostShares)
        let fallbacks = [home + "/.colima/default/docker.sock", home + "/.docker/run/docker.sock",
                         "/var/run/docker.sock"]
        for fallback in fallbacks {
            XCTAssertFalse(DockerRuntime(executable: docker, socket: fallback).requiresNoHostShares, fallback)
        }
    }

    func testOnlyExactColimaSocketsCanSelectAProfile() async throws {
        for profile in ["nexus", "default"] {
            let path = home + "/.colima/" + profile + "/docker.sock"
            XCTAssertEqual(HostMountInventory.profile(for: path, home: home), profile)
            XCTAssertEqual(HostMountInventory.profile(for: "unix://" + path, home: home), profile)
        }
        for path in ["/var/run/docker.sock", home + "/.colima/nexus/../other/docker.sock",
                     home + "/.orbstack/run/docker.sock", home + "/.docker/run/docker.sock",
                     home + "/.colima/nexus/docker.sock.other", "unix:///tmp/other.sock"] {
            XCTAssertNil(HostMountInventory.profile(for: path, home: home))
            // These paths are not the real account's, so no command runs: the profile is unknown.
            let check = try await HostMountInventory.check(socket: path)
            XCTAssertEqual(check.outcome, .unknown)
            XCTAssertTrue(check.text.contains(path), check.text)
        }
    }

    func testLiveNexusProfileInventory() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NEXUS_VERIFY_MOUNT_LIVE"] == "1",
                          "Opt in after starting the dedicated Colima VM.")
        let socket = FileManager.default.homeDirectoryForCurrentUser.path + "/.colima/nexus/docker.sock"
        let check = try await HostMountInventory.check(socket: socket)
        print(check.text)
        XCTAssertNotEqual(check.outcome, .unknown, check.text)
        XCTAssertFalse(check.text.contains(FileManager.default.homeDirectoryForCurrentUser.path), "Home shown as ~")
    }
}
