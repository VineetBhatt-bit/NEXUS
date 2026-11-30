# Reporting a security issue

Use the repository's **Security → Report a vulnerability** if private vulnerability reporting is enabled. If it is unavailable, contact the repository owner through their GitHub profile and request a private reporting channel. Keep sensitive details, actual session data and credentials out of public issues.

Provide the version or commit, macOS version, affected workflow, observed impact and a minimal synthetic example. The maintainer will coordinate investigation and disclosure. This is a development build with no published support or response-time guarantee.

The project uses local user-authorized capture, per-source cloud scope, Keychain-held encryption keys, authenticated encryption and restricted Linux containers. The maintainer must review untrusted inputs, changes to data flows and packaging provenance. Consult [the threat model](docs/THREAT_MODEL.md) and [privacy behavior](PRIVACY.md).
