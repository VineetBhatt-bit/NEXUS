// Copyright (c) 2026 Vineet Bhatt
import Foundation

struct DockerRuntime: VerificationRuntime {
    let executable: URL
    let socket: String

    /// Uses the dedicated Colima `nexus` VM, or, only when it is absent, the one other supported
    /// socket the developer named in `allowedFallbackSocket` (VERI-3). Nothing else is tried.
    static func locate(allowedFallbackSocket: String?) -> DockerRuntime? {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser.path
        let binaries = ["/opt/homebrew/bin/docker", "/usr/local/bin/docker",
                        "/Applications/Docker.app/Contents/Resources/bin/docker"]
        guard let binary = binaries.first(where: fileManager.isExecutableFile(atPath:)),
              let socket = chooseSocket(home: home, allowedFallbackSocket: allowedFallbackSocket,
                                        exists: fileManager.fileExists(atPath:)) else { return nil }
        return DockerRuntime(executable: URL(fileURLWithPath: binary), socket: socket)
    }

    /// A stale or unresponsive preferred daemon is reported by its own probe.
    /// Only its absence permits considering the single explicitly authorized socket.
    static func chooseSocket(home: String, allowedFallbackSocket: String?, exists: (String) -> Bool) -> String? {
        let preferred = home + "/.colima/nexus/docker.sock"
        if exists(preferred) { return preferred }
        let supported = [home + "/.docker/run/docker.sock", home + "/.colima/default/docker.sock",
                         home + "/.orbstack/run/docker.sock", "/var/run/docker.sock"]
        guard let alternative = allowedFallbackSocket, supported.contains(alternative), exists(alternative) else {
            return nil
        }
        return alternative
    }

    /// The dedicated VM must share no host folder before untrusted code runs in it. A fallback
    /// daemon was authorized by the developer with its risk, so it is reported, not gated.
    var requiresNoHostShares: Bool {
        socket == FileManager.default.homeDirectoryForCurrentUser.path + "/.colima/nexus/docker.sock"
    }

    func hostShareCheck() async throws -> HostMountInventory.Check {
        try await HostMountInventory.check(socket: socket)
    }

    func selectImage(for language: CodingLanguage) async throws -> String {
        let format = "{{.OSType}}|{{.MemoryLimit}}|{{.SwapLimit}}|{{.PidsLimit}}|{{.CPUCfsQuota}}|"
            + "{{json .SecurityOptions}}"
        let probe = try await probeDaemon(["info", "--format", format], seconds: 7)
        guard probe.status == 0 else {
            throw RunnerError.unavailable("The local Docker daemon is unavailable. "
                                          + String(decoding: probe.stderr.prefix(512), as: UTF8.self))
        }
        guard Self.supportsLimits(String(decoding: probe.stdout, as: UTF8.self)) else {
            throw RunnerError.unavailable("The local Docker daemon must enforce Linux memory, swap, process, CPU "
                                          + "and seccomp controls.")
        }
        let tiers = language == .python || language == .sql ? ["core", "full"] : ["full"]
        let pinDirectory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/NEXUS AI Verifier", isDirectory: true)
        for tier in tiers {
            try Task.checkCancellation()
            let pinURL = pinDirectory.appendingPathComponent(tier + ".id")
            guard let pin = try? String(contentsOf: pinURL, encoding: .utf8)
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  pin.utf8.count == 71,
                  pin.range(of: #"^sha256:[0-9a-f]{64}$"#, options: .regularExpression) != nil else { continue }
            let result = try await probeDaemon(["image", "inspect", "--format", "{{json .}}", pin], seconds: 5)
            if result.status == 0, Self.matchesImage(result.stdout, pin: pin) { return pin }
        }
        throw RunnerError.unavailable("Build the local verifier with scripts/verification-build.sh \(tiers[0]) "
                                      + "to register its image digest.")
    }

    static func matchesImage(_ data: Data, pin: String) -> Bool {
        guard let metadata = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let identity = metadata["Id"] as? String, identity == pin,
              let config = metadata["Config"] as? [String: Any] else { return false }
        guard let volumes = config["Volumes"], !(volumes is NSNull) else { return true }
        return (volumes as? [String: Any])?.isEmpty == true
    }

    static func supportsLimits(_ output: String) -> Bool {
        let parts = output.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "|")
        guard parts.count == 6, parts[0] == "linux", parts[1...4].allSatisfy({ $0 == "true" }),
              let options = try? JSONDecoder().decode([String].self, from: Data(parts[5].utf8)) else { return false }
        let profiles = options.filter { $0.split(separator: ",").contains("name=seccomp") }
        return profiles == ["name=seccomp,profile=builtin"]
    }

    static func runArguments(name: String, image: String) -> [String] {
        ["run", "--rm", "--interactive", "--pull=never", "--name", name, "--network=none", "--ipc=private",
         "--read-only", "--cap-drop=ALL", "--security-opt=no-new-privileges=true", "--user=65534:65534",
         "--pids-limit=64", "--cpus=1", "--memory=512m", "--memory-swap=512m", "--shm-size=4m",
         "--ulimit", "cpu=24:26", "--ulimit", "fsize=33554432:33554432", "--ulimit", "nofile=128:128",
         "--ulimit", "core=0:0", "--tmpfs", "/work:rw,exec,nosuid,nodev,size=192m,mode=0700,uid=65534,gid=65534",
         "--tmpfs", "/tmp:rw,noexec,nosuid,nodev,size=24m,mode=1777", "--log-driver=none",
         "--workdir=/work", "--no-healthcheck", "--entrypoint=/usr/bin/timeout", image,
         "--signal=KILL", "30", "/usr/bin/python3", "-I", "/opt/nexus/runner.py"]
    }

    func runCase(image: String, payload: Data) async throws -> CLIResult {
        let name = "nexus-case-" + UUID().uuidString.lowercased()
        do {
            let result = try await invoke(Self.runArguments(name: name, image: image), input: payload, seconds: 35)
            return result
        } catch {
            // Cleanup uses a fresh task so cancellation of the requesting view cannot cancel cleanup.
            _ = await Task.detached {
                try? await self.invoke(["container", "rm", "--force", name], seconds: 5)
            }.value
            throw error
        }
    }

    private func probeDaemon(_ arguments: [String], seconds: TimeInterval) async throws -> CLIResult {
        do { return try await invoke(arguments, seconds: seconds) }
        catch RunnerError.resourceLimit {
            throw RunnerError.unavailable("The local Docker daemon exceeded its response limit while checking "
                                          + "the runtime.")
        }
    }

    private func invoke(_ arguments: [String], input: Data = Data(), seconds: TimeInterval) async throws -> CLIResult {
        try await BoundedProcess.run(executable: executable, arguments: ["--host", "unix://" + socket] + arguments,
                                     input: input, timeout: seconds)
    }
}
