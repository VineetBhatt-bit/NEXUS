// Copyright (c) 2026 Vineet Bhatt
import Darwin
import Foundation

/// Runs trusted local runtime tools with a caller-selected, minimal environment.
enum BoundedProcess {
    private final class CancellationFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false
        func cancel() { lock.withLock { cancelled = true } }
        var isCancelled: Bool { lock.withLock { cancelled } }
    }

    /// The environment the Docker CLI runs with: no user configuration, credentials or plugins.
    static let dockerEnvironment = ["PATH": "/usr/bin:/bin", "HOME": "/var/empty",
                                    "DOCKER_CONFIG": "/var/empty/.nexus-docker"]

    static func run(executable: URL, arguments: [String], input: Data, timeout: TimeInterval,
                    environment: [String: String] = dockerEnvironment) async throws -> CLIResult {
        let flag = CancellationFlag()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    do {
                        let result = try execute(executable, arguments, input, timeout, environment, flag)
                        continuation.resume(returning: result)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: { flag.cancel() }
    }

    private static func execute(_ executable: URL, _ arguments: [String], _ input: Data, _ timeout: TimeInterval,
                                _ environment: [String: String], _ flag: CancellationFlag) throws -> CLIResult {
        if flag.isCancelled { throw CancellationError() }
        let child = Process()
        child.executableURL = executable
        child.arguments = arguments
        child.environment = environment
        child.currentDirectoryURL = URL(fileURLWithPath: "/")
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        var pair = [Int32](repeating: -1, count: 2)
        guard socketpair(AF_UNIX, SOCK_STREAM, 0, &pair) == 0 else { throw POSIXError(.ENFILE) }
        let writer = FileHandle(fileDescriptor: pair[0], closeOnDealloc: true)
        let reader = FileHandle(fileDescriptor: pair[1], closeOnDealloc: true)
        var enabled: Int32 = 1
        guard setsockopt(pair[0], SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout<Int32>.size)) == 0 else {
            throw POSIXError(.EIO)
        }
        let outFD = stdoutPipe.fileHandleForReading.fileDescriptor
        let errFD = stderrPipe.fileHandleForReading.fileDescriptor
        for fd in [pair[0], outFD, errFD] {
            guard fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK) != -1 else { throw POSIXError(.EIO) }
        }
        child.standardInput = reader
        child.standardOutput = stdoutPipe
        child.standardError = stderrPipe
        try child.run()
        try? reader.close()
        var finished = false
        defer {
            if !finished && child.isRunning { kill(child.processIdentifier, SIGKILL) }
            child.waitUntilExit()
            try? writer.close()
        }
        var offset = 0
        var inputOpen = true
        var outOpen = true
        var errOpen = true
        var stdout = Data()
        var stderr = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .milliseconds(Int64(timeout * 1000)))
        while inputOpen || outOpen || errOpen || child.isRunning {
            if flag.isCancelled { throw CancellationError() }
            if clock.now >= deadline { throw RunnerError.resourceLimit }
            if inputOpen && offset == input.count {
                shutdown(pair[0], SHUT_WR)
                inputOpen = false
            }
            var descriptors = [
                pollfd(fd: inputOpen ? pair[0] : -1, events: Int16(POLLOUT), revents: 0),
                pollfd(fd: outOpen ? outFD : -1, events: Int16(POLLIN), revents: 0),
                pollfd(fd: errOpen ? errFD : -1, events: Int16(POLLIN), revents: 0)
            ]
            let ready = poll(&descriptors, nfds_t(descriptors.count), 50)
            if ready == -1 {
                if errno == EINTR { continue }
                throw POSIXError(.EIO)
            }
            if descriptors[0].revents != 0 {
                let written = input.withUnsafeBytes { bytes in
                    Darwin.write(pair[0], bytes.baseAddress!.advanced(by: offset), min(16_384, bytes.count - offset))
                }
                if written > 0 { offset += written }
                else if written < 0 && errno != EAGAIN && errno != EINTR {
                    inputOpen = false
                    if errno != EPIPE && errno != ECONNRESET { throw POSIXError(.EIO) }
                }
            }
            for index in [1, 2] where descriptors[index].revents != 0 {
                let count = Darwin.read(descriptors[index].fd, &buffer, buffer.count)
                if count > 0 {
                    guard stdout.count + stderr.count + count <= 65_536 else { throw RunnerError.resourceLimit }
                    if index == 1 { stdout.append(contentsOf: buffer.prefix(count)) }
                    else { stderr.append(contentsOf: buffer.prefix(count)) }
                } else if count == 0 {
                    if index == 1 { outOpen = false } else { errOpen = false }
                } else if errno != EINTR && errno != EAGAIN {
                    throw POSIXError(.EIO)
                }
            }
        }
        finished = true
        return CLIResult(status: child.terminationStatus, stdout: stdout, stderr: stderr)
    }
}
