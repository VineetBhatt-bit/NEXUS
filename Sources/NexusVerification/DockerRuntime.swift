// Copyright (c) 2026 Vineet Bhatt
import Foundation

struct DockerRuntime: VerificationRuntime {
    let executable: URL
    let socket: String

    static func locate() -> DockerRuntime? {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser.path
        let binaries = ["/opt/homebrew/bin/docker", "/usr/local/bin/docker", "/Applications/Docker.app/Contents/Resources/bin/docker"]
        let sockets = ["/.colima/nexus/docker.sock", "/.docker/run/docker.sock", "/.colima/default/docker.sock", "/.orbstack/run/docker.sock"].map { home + $0 } + ["/var/run/docker.sock"]
        guard let binary = binaries.first(where: fileManager.isExecutableFile(atPath:)),
              let socket = sockets.first(where: fileManager.fileExists(atPath:)) else { return nil }
        return DockerRuntime(executable: URL(fileURLWithPath: binary), socket: socket)
    }

    func selectImage(for language: CodingLanguage) async throws -> String {
        let probe = try await invoke(["info", "--format", "{{.OSType}}|{{.MemoryLimit}}|{{.SwapLimit}}|{{.PidsLimit}}|{{.CPUCfsQuota}}|{{json .SecurityOptions}}"], seconds: 7)
        guard probe.status == 0 else {
            throw RunnerError.unavailable("The local Docker daemon is unavailable. " + String(decoding: probe.stderr.prefix(512), as: UTF8.self))
        }
        guard Self.supportsLimits(String(decoding: probe.stdout, as: UTF8.self)) else {
            throw RunnerError.unavailable("The local Docker daemon must enforce Linux memory, swap, process, CPU and seccomp controls.")
        }
        let tags = language == .python || language == .sql ? ["nexus-verifier:core-1", "nexus-verifier:1"] : ["nexus-verifier:1"]
        var diagnostic = ""
        for tag in tags {
            try Task.checkCancellation()
            let result = try await invoke(["image", "inspect", "--format", "{{.Id}}", tag], seconds: 5)
            let id = String(decoding: result.stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if result.status == 0, id.range(of: #"^sha256:[0-9a-f]{64}$"#, options: .regularExpression) != nil { return id }
            diagnostic = String(decoding: result.stderr.prefix(512), as: UTF8.self)
        }
        throw RunnerError.unavailable("Start the local Docker VM and build \(tags[0]) from packaging/verification. \(diagnostic)")
    }

    static func supportsLimits(_ output: String) -> Bool {
        let parts = output.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "|")
        return parts.count == 6 && parts[0] == "linux" && parts[1...4].allSatisfy { $0 == "true" }
            && parts[5].contains("name=seccomp")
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

    private func invoke(_ arguments: [String], input: Data = Data(), seconds: TimeInterval) async throws -> CLIResult {
        try await BoundedProcess.run(executable: executable, arguments: ["--host", "unix://" + socket] + arguments,
                                     input: input, timeout: seconds)
    }
}
