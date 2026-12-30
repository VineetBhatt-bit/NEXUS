// Copyright (c) 2026 Vineet Bhatt
import Foundation

/// Where the local Ollama service listens: always this Mac's loopback address, 127.0.0.1, on a port
/// the user may choose. Ollama's own default, 11434, is the app's default.
///
/// Only the port can change. No host name, address or scheme is ever read from a setting, so local
/// and hybrid requests never leave this Mac through the local route. Ports below 1024 are refused:
/// Ollama does not use them by default, and on macOS they belong to system services.
public struct OllamaEndpoint: Sendable, Hashable {
    /// The only host the local service is reached on.
    public static let host = "127.0.0.1"
    /// Ollama's own default port.
    public static let defaultPort = 11_434
    /// The ports a user may choose.
    public static let ports = 1_024...65_535
    /// Ollama's default address, 127.0.0.1:11434.
    public static let standard = OllamaEndpoint(checkedPort: defaultPort)

    /// The port, always within `ports`.
    public let port: Int

    /// The service on `port` of this Mac, or nil when `port` is outside `ports`.
    public init?(port: Int) {
        guard Self.ports.contains(port) else {
            return nil
        }
        self.init(checkedPort: port)
    }

    /// The service on the port typed in `text`, or nil when `text` is not a port in `ports`.
    ///
    /// ASCII spaces, tabs and line breaks around the number are ignored. Anything else must be an
    /// ASCII digit, at most five of them: signs, separators, invisible characters, other scripts'
    /// digits and hexadecimal are refused.
    public init?(text: String) {
        let trimmed = text.trimmingCharacters(in: Self.ignoredAround)
        let digits = trimmed.utf8
        guard (1...5).contains(digits.count),
              digits.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }),
              let port = Int(trimmed) else {
            return nil
        }
        self.init(port: port)
    }

    /// What `init(text:)` ignores around the number.
    private static let ignoredAround = CharacterSet(charactersIn: " \t\r\n")

    private init(checkedPort: Int) {
        port = checkedPort
    }

    /// "127.0.0.1:<port>", as messages name the service.
    public var address: String {
        Self.host + ":" + String(port)
    }

    /// The service's root, http://127.0.0.1:<port>.
    public var base: URL {
        // A loopback address and a port of at most five digits always make a valid URL.
        URL(string: "http://" + address)!
    }

    /// The URL of the service's `path`, such as "api/tags".
    public func url(_ path: String) -> URL {
        base.appending(path: path)
    }
}
