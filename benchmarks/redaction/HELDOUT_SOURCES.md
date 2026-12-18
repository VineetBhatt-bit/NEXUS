# Documents for the held-out writer: sources

Copyright (c) 2026 Vineet Bhatt.

This file records the URL of each document in PROTOCOL.md, Appendix A, "Documents for the held-out writer", as
that section requires before the writer's session (protocol version 2, 2026-12-18). Each document of the list was
found on its publisher's own site by one agent on 2026-12-17 and checked again by a second, which did not fetch again
every page that had refused access; the rows checked on 2026-12-17 or 2026-12-18 by the coordinating agent say so in the
"States" column or are the three rows version 2 adds. Only web fetches were used, and long pages were read in part.
The "States" column says, in our words, what the cited section was seen to state, for the rows whose source names a
format; "document only" means only the document itself was to be confirmed. Documents marked "not obtained" or "sold" are not given to the writer
(PROTOCOL.md, "Version 2", item 4). No document is saved in the repository. The copies given to the writer were
saved on 2026-12-18 and are listed with their SHA-256 in benchmarks/redaction/HELDOUT_WRITER_FILES.sha256; S3-PRESIGN
could not be saved with its content, and SWIFTBOOK is given as the book's source chapter (HELDOUT_WRITER.md, "What the
writer gets").

## RFCs and OpenID Connect

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| RFC2606 | RFC 2606 (reserved top-level DNS names) | https://www.rfc-editor.org/rfc/rfc2606.html | 2026-12-17 | confirmed | document only |
| RFC3339 | RFC 3339 (Date and Time on the Internet: Timestamps) | https://www.rfc-editor.org/rfc/rfc3339.html | 2026-12-18 | confirmed | a free profile of ISO 8601, given in place of ISO 8601 (version 2) |
| RFC3986 | RFC 3986 (URI generic syntax) | https://www.rfc-editor.org/rfc/rfc3986.html | 2026-12-17 | confirmed | §3.2.1's userinfo grammar, which admits neither `@` nor `/` (GAP-URL-PASSWORD-RAW); §3.4 the query |
| RFC4343 | RFC 4343 (DNS case insensitivity) | https://www.rfc-editor.org/rfc/rfc4343.html | 2026-12-17 | confirmed | document only |
| RFC4648 | RFC 4648 (Base16, Base32, Base64) | https://www.rfc-editor.org/rfc/rfc4648.html | 2026-12-17 | confirmed | §5 base64url alphabet |
| RFC5322 | RFC 5322 (Internet Message Format) | https://www.rfc-editor.org/rfc/rfc5322.html | 2026-12-17 | confirmed | §3.4.1 addr-spec (local-part@domain) |
| RFC5915 | RFC 5915 (EC private key structure) | https://www.rfc-editor.org/rfc/rfc5915.html | 2026-12-17 | confirmed | the `EC PRIVATE KEY` label (seen by the coordinating agent on 2026-12-18) |
| RFC5958 | RFC 5958 (Asymmetric Key Packages) | https://www.rfc-editor.org/rfc/rfc5958.html | 2026-12-17 | confirmed | the `PRIVATE KEY` and `ENCRYPTED PRIVATE KEY` labels (seen by the coordinating agent on 2026-12-18) |
| RFC6265 | RFC 6265 (HTTP state management: Cookie, Set-Cookie) | https://www.rfc-editor.org/rfc/rfc6265.html | 2026-12-17 | confirmed | document only |
| RFC6749 | RFC 6749 (OAuth 2.0) | https://www.rfc-editor.org/rfc/rfc6749.html | 2026-12-17 | confirmed | §4.2.2 access token in the URI fragment; §6 refresh token request parameters |
| RFC6750 | RFC 6750 (OAuth 2.0 Bearer Token Usage) | https://www.rfc-editor.org/rfc/rfc6750.html | 2026-12-17 | confirmed | §2.1 Authorization: Bearer b64token syntax |
| RFC7468 | RFC 7468 (textual encodings of PKIX, PKCS and CMS) | https://www.rfc-editor.org/rfc/rfc7468.html | 2026-12-17 | confirmed | the BEGIN/END boundary with five dashes, and the `PRIVATE KEY` and `ENCRYPTED PRIVATE KEY` labels |
| RFC7515 | RFC 7515 (JSON Web Signature) | https://www.rfc-editor.org/rfc/rfc7515.html | 2026-12-17 | confirmed | compact serialization: three base64url parts joined by dots |
| RFC7516 | RFC 7516 (JSON Web Encryption) | https://www.rfc-editor.org/rfc/rfc7516.html | 2026-12-17 | confirmed | compact serialization: five parts |
| RFC7519 | RFC 7519 (JSON Web Token) | https://www.rfc-editor.org/rfc/rfc7519.html | 2026-12-17 | confirmed | §6 unsecured JWTs (alg none) |
| RFC7617 | RFC 7617 (HTTP Basic authentication) | https://www.rfc-editor.org/rfc/rfc7617.html | 2026-12-17 | confirmed | document only |
| RFC8017 | RFC 8017 (PKCS #1 v2.2, RSA) | https://www.rfc-editor.org/rfc/rfc8017.html | 2026-12-17 | confirmed | document only |
| RFC8259 | RFC 8259 (JSON) | https://www.rfc-editor.org/rfc/rfc8259.html | 2026-12-17 | confirmed | document only |
| RFC9110 | RFC 9110 (HTTP Semantics) | https://www.rfc-editor.org/rfc/rfc9110.html | 2026-12-17 | confirmed | §5 fields; §11.6.2 Authorization header |
| RFC9562 | RFC 9562 (UUIDs) | https://www.rfc-editor.org/rfc/rfc9562.html | 2026-12-17 | confirmed | document only |
| RFC9580 | RFC 9580 (OpenPGP) | https://www.rfc-editor.org/rfc/rfc9580.html | 2026-12-17 | confirmed | §6.2.1 the armor header line between five dashes, with the PGP block labels |
| OIDC | OpenID Connect Core 1.0 | https://openid.net/specs/openid-connect-core-1_0.html | 2026-12-17 | confirmed | the id_token parameter |

## Standards and specifications

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| E164 | ITU-T Recommendation E.164 | https://www.itu.int/rec/T-REC-E.164 | 2026-12-17 | confirmed | maximum of 15 digits; country codes |
| E123 | ITU-T Recommendation E.123 | https://www.itu.int/rec/T-REC-E.123 | 2026-12-17 | confirmed | the + prefix and grouping notation |
| IBANDAT | python-stdnum stdnum/iban.dat at commit 6070c60af5d4eb747551963105d8a12e3e1d24ff | https://github.com/arthurdejong/python-stdnum/blob/6070c60af5d4eb747551963105d8a12e3e1d24ff/stdnum/iban.dat | 2026-12-17 | confirmed | its header says it was generated from iban-registry-v101 |
| LUHN | US Patent 2,950,048 (H. P. Luhn), Computer for verifying numbers | https://patents.google.com/patent/US2950048A/en | 2026-12-17 | confirmed | the check-digit method (alternate digits doubled and their digits summed), without the name |
| MOD9710 | ISO 7064 MOD 97-10 check as used for IBAN (SWIFT IBAN Registry; ISO/IEC 7064:2003) | https://www.swift.com/standards/data-standards/iban | 2026-12-17 | not obtained | the publisher (SWIFT) refuses automated access |
| ICAO9303 | ICAO Doc 9303, Machine Readable Travel Documents (8th edition), Parts 3 to 6 | https://www.icao.int/publications/doc-series/doc-9303 | 2026-12-17 | not obtained | the publisher refuses automated access |
| ISO8601 | ISO 8601-1:2019 Date and time, Representations for information interchange, Part 1: Basic rules | https://www.iso.org/standard/70907.html | 2026-12-17 | sold | sold by ISO; not supplied, RFC 3339 is given instead |
| YAML | YAML 1.2.2 specification | https://yaml.org/spec/1.2.2/ | 2026-12-17 | confirmed | block mappings; plain and quoted scalars |
| XML | W3C Extensible Markup Language (XML) 1.0 (Fifth Edition) | https://www.w3.org/TR/xml/ | 2026-12-17 | confirmed | document only |
| POSIX | POSIX.1-2017 (IEEE Std 1003.1-2017, Open Group Base Specifications Issue 7, 2018 edition) | https://pubs.opengroup.org/onlinepubs/9699919799/ | 2026-12-17 | confirmed | the four pages |
| VERHOEFF | J. Verhoeff (1969), Error Detecting Decimal Codes, Mathematical Centre Tract 29 | https://ir.cwi.nl/pub/13045 | 2026-12-17 | confirmed | whether a public copy exists (for example the CWI repository) |

## Languages and libraries

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| ECMASCRIPT | ECMAScript Language Specification (current edition) | https://tc39.es/ecma262/ | 2026-12-17 | confirmed | document only |
| GOSPEC | The Go Programming Language Specification | https://go.dev/ref/spec | 2026-12-17 | confirmed | document only |
| RUSTREF | The Rust Reference | https://doc.rust-lang.org/reference/ | 2026-12-17 | confirmed | let statements |
| PYREF | Python Language Reference | https://docs.python.org/3/reference/ | 2026-12-17 | confirmed | assignment statements; string and bytes literals (incl. triple-quoted) |
| PEP249 | PEP 249 (Python Database API Specification v2.0) | https://peps.python.org/pep-0249/ | 2026-12-17 | confirmed | paramstyle |
| PEP257 | PEP 257 (Docstring Conventions) | https://peps.python.org/pep-0257/ | 2026-12-17 | confirmed | document only |
| PEP318 | PEP 318 (Decorators) | https://peps.python.org/pep-0318/ | 2026-12-17 | confirmed | document only |
| PEP465 | PEP 465 (matrix multiplication operator @) | https://peps.python.org/pep-0465/ | 2026-12-17 | confirmed | document only |
| PEP526 | PEP 526 (variable annotations) | https://peps.python.org/pep-0526/ | 2026-12-17 | confirmed | document only |
| PYARGPARSE | Python documentation, argparse | https://docs.python.org/3/library/argparse.html | 2026-12-17 | confirmed | add_argument default= |
| PYOSENV | Python documentation, os.getenv and os.environ | https://docs.python.org/3/library/os.html | 2026-12-17 | confirmed | document only |
| PYGETPASS | Python documentation, getpass | https://docs.python.org/3/library/getpass.html | 2026-12-17 | confirmed | document only |
| PYFORMAT | Python documentation, format string syntax | https://docs.python.org/3/library/string.html#format-string-syntax | 2026-12-17 | confirmed | document only |
| SWIFTBOOK | The Swift Programming Language (docs.swift.org book) | https://docs.swift.org/swift-book/documentation/the-swift-programming-language/ | 2026-12-17 | confirmed | constants and variables; optionals |
| TSHANDBOOK | TypeScript Handbook | https://www.typescriptlang.org/docs/handbook/intro.html | 2026-12-17 | confirmed | type annotations |
| KOTLINPROPS | Kotlin documentation, properties | https://kotlinlang.org/docs/properties.html | 2026-12-17 | confirmed | document only |
| JAVAPROPS | Java SE API documentation, java.util.Properties load(Reader) | https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/util/Properties.html#load(java.io.Reader) | 2026-12-17 | confirmed | the key=value / key:value line format |
| NODEENV | Node.js documentation, process.env | https://nodejs.org/api/process.html#processenv | 2026-12-17 | confirmed | document only |
| PHPMYSQLI | PHP manual, mysqli_connect | https://www.php.net/manual/en/mysqli.construct.php | 2026-12-17 | confirmed | document only |
| PHPARRAYS | PHP manual, arrays | https://www.php.net/manual/en/language.types.array.php | 2026-12-17 | confirmed | document only |
| RUBYHASH | Ruby documentation, Hash literals | https://docs.ruby-lang.org/en/master/syntax/literals_rdoc.html | 2026-12-17 | confirmed | document only |

## Provider token and webhook documents

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| GH-AUTH | GitHub Docs, About authentication to GitHub | https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/about-authentication-to-github | 2026-12-17 | confirmed | GitHub token prefixes ghp_, gho_, ghu_, ghs_, ghr_ and github_pat_ |
| GH-PAT | GitHub Docs, Managing your personal access tokens | https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens | 2026-12-17 | confirmed | fine-grained personal access tokens |
| AWS-IAMID | AWS IAM User Guide, IAM identifiers | https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_identifiers.html | 2026-12-17 | confirmed | unique ID prefixes AKIA (access key) and ASIA (temporary access key) |
| SLACK-TOKENS | Slack API documentation, Token types | https://docs.slack.dev/authentication/tokens | 2026-12-17 | confirmed | `xoxb-` and `xoxp-` only (page now titled "Tokens") |
| SLACK-ROTATION | Slack API documentation, token rotation (refresh tokens) | https://docs.slack.dev/authentication/using-token-rotation | 2026-12-17 | confirmed | `xoxe-` in an example response only |
| SLACK-WEBHOOKS | Slack API documentation, Sending messages using incoming webhooks | https://docs.slack.dev/messaging/sending-messages-using-incoming-webhooks | 2026-12-17 | confirmed | URLs of the form https://hooks.slack.com/services/T.../B.../... |
| SLACK-WORKFLOW | Slack documentation on workflow webhook triggers | https://slack.com/help/articles/360041352714-Build-a-workflow--Create-a-workflow-that-starts-outside-of-Slack | 2026-12-17 | confirmed | `hooks.slack.com/triggers/` only |
| STRIPE-KEYS | Stripe Docs, API keys | https://docs.stripe.com/keys | 2026-12-17 | confirmed | `sk_live_`, `sk_test_`, `rk_live_` and the `rk_` prefix of restricted keys; `rk_test_` is not written out |
| STRIPE-TESTING | Stripe Docs, Testing | https://docs.stripe.com/testing | 2026-12-17 | confirmed | test card numbers |
| HF-TOKENS | Hugging Face Hub documentation, User access tokens | https://huggingface.co/docs/hub/security-tokens | 2026-12-17 | confirmed | `hf_` in examples only; no format rule |
| GITLAB-TOKENS | GitLab Docs, GitLab token overview | https://docs.gitlab.com/security/tokens/ | 2026-12-17 | confirmed | prefix glpat- |
| NPM-TOKENS | npm Docs, About access tokens | https://docs.npmjs.com/about-access-tokens | 2026-12-17 | confirmed | no token prefix (the GitHub Blog announcement, next row, states it) |
| NPM-BLOG | GitHub Blog, "Announcing npm's new access token format" | https://github.blog/security/announcing-npms-new-access-token-format/ | 2026-12-17 | confirmed | the prefix `npm` and the `_` delimiter |
| PYPI-TOKENS | PyPI documentation, "Secret reporting API" (in place of the PyPI Help entry on API tokens) | https://docs.pypi.org/api/secrets/ | 2026-12-17 | confirmed | the `pypi` prefix and the `-` separator (replaces the PyPI Help entry, which no longer exists) |
| VAULT-TOKENS | HashiCorp Vault documentation, Tokens | https://developer.hashicorp.com/vault/docs/concepts/tokens | 2026-12-17 | confirmed | token prefixes hvs. and hvb. |
| VAULT-HTTP | HashiCorp Vault HTTP API documentation | https://developer.hashicorp.com/vault/api-docs | 2026-12-17 | confirmed | the X-Vault-Token header |
| TELEGRAM | Telegram Bot API documentation (Authorizing your bot, Making requests) | https://core.telegram.org/bots/api | 2026-12-17 | confirmed | token form digits:characters, and https://api.telegram.org/bot<token>/METHOD_NAME |
| DISCORD-WEBHOOK | Discord Developer Documentation, Webhook resource (Execute Webhook) | https://docs.discord.com/developers/resources/webhook | 2026-12-17 | confirmed | the path /webhooks/{webhook.id}/{webhook.token} |
| DISCORD-API | Discord Developer Documentation, API Reference (API versioning) | https://docs.discord.com/developers/reference | 2026-12-17 | confirmed | versioned base URL https://discord.com/api/v{version} |

## Products and tools

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| S3-PRESIGN | Amazon S3 API Reference, Authenticating Requests: Using Query Parameters (AWS Signature Version 4) | https://docs.aws.amazon.com/AmazonS3/latest/API/sigv4-query-string-auth.html | 2026-12-17 | confirmed | X-Amz-Credential, X-Amz-Signature query parameters |
| GCS-V4 | Google Cloud Storage, Signing URLs manually (V4 signing process) | https://docs.cloud.google.com/storage/docs/access-control/signing-urls-manually | 2026-12-17 | confirmed | X-Goog-Signature query parameter |
| WHATSAPP | WhatsApp Help Center, How to use click to chat | https://faq.whatsapp.com/5913398998672934/?locale=en_US | 2026-12-17 | confirmed | https://wa.me/<number> with the number in international format |
| CURL | curl manual page (curl.se, latest) | https://curl.se/docs/manpage.html | 2026-12-17 | confirmed | -u, --user <user:password> |
| MYSQL-CREATEUSER | MySQL 8.0 Reference Manual, 15.7.1.3 CREATE USER Statement | https://dev.mysql.com/doc/refman/8.0/en/create-user.html | 2026-12-17 | confirmed | IDENTIFIED BY 'auth_string' |
| MYSQL-OPTIONS | MySQL 8.0 Reference Manual, 6.2.3 Command Options for Connecting to the Server | https://dev.mysql.com/doc/refman/8.0/en/connection-options.html | 2026-12-17 | confirmed | --password / -p[password] (attached value) |
| ORACLE-CREATEUSER | Oracle Database SQL Language Reference, CREATE USER (19c) | https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-USER.html | 2026-12-17 | confirmed | IDENTIFIED BY password |
| PG-CREATEROLE | PostgreSQL documentation, CREATE ROLE | https://www.postgresql.org/docs/current/sql-createrole.html | 2026-12-17 | confirmed | PASSWORD 'password' |
| PG-CONNSTR | PostgreSQL documentation, libpq 32.1.1 Connection Strings | https://www.postgresql.org/docs/current/libpq-connect.html | 2026-12-17 | confirmed | postgresql://user:password@host URIs |
| PG-ENVVARS | PostgreSQL documentation, libpq 32.15 Environment Variables | https://www.postgresql.org/docs/current/libpq-envars.html | 2026-12-17 | confirmed | PGPASSWORD |
| DOCKER-ENV | Docker Docs, Dockerfile reference (ENV) | https://docs.docker.com/reference/dockerfile/ | 2026-12-17 | confirmed | ENV key=value and the ENV key value form |
| DOCKER-COMPOSE-ENV | Docker Docs, Set, use, and manage variables in a Compose file with interpolation (.env syntax and interpolation) | https://docs.docker.com/compose/how-tos/environment-variables/variable-interpolation/ | 2026-12-17 | confirmed | document only |
| DOCKER-SECRETS | Docker Docs, Manage sensitive data with Docker secrets | https://docs.docker.com/engine/swarm/secrets/ | 2026-12-17 | confirmed | /run/secrets/ |
| DOCKER-LOGIN | Docker CLI reference, docker login | https://docs.docker.com/reference/cli/docker/login/ | 2026-12-17 | confirmed | --password / -p |
| K8S-ENV | Kubernetes documentation, Define Environment Variables for a Container | https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/ | 2026-12-17 | confirmed | env: - name: / value: |
| APPLE-PLIST | Apple Developer Documentation Archive, Understanding XML Property Lists | https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/PropertyLists/UnderstandXMLPlist/UnderstandXMLPlist.html | 2026-12-17 | confirmed | <key>/<string> pairs |
| MS-CONNSTR | Microsoft Learn, Connection String Syntax (ADO.NET) | https://learn.microsoft.com/en-us/dotnet/framework/data/adonet/connection-string-syntax | 2026-12-17 | confirmed | `Password=`; `PWD` is listed by the `SqlConnection.ConnectionString` reference (next row) |
| MS-SQLCONNSTR | Microsoft Learn, `SqlConnection.ConnectionString` reference | https://learn.microsoft.com/en-us/dotnet/api/system.data.sqlclient.sqlconnection.connectionstring | 2026-12-17 | confirmed | the keywords `Password` and `PWD` |
| REQUESTS-AUTH | Requests documentation, Authentication | https://requests.readthedocs.io/en/latest/user/authentication/ | 2026-12-17 | confirmed | auth=('user', 'pass') |
| PYDANTIC-SECRETSTR | pydantic documentation, SecretStr (API reference: pydantic.types) | https://pydantic.dev/docs/validation/latest/api/pydantic/types/ | 2026-12-17 | confirmed | document only |
| SPHINX-FIELDS | Sphinx documentation, The Python Domain (info field lists) | https://www.sphinx-doc.org/en/master/usage/domains/python.html | 2026-12-17 | confirmed | document only |
| JINJA | Jinja documentation, Template Designer Documentation (3.1.x) | https://jinja.palletsprojects.com/en/stable/templates/ | 2026-12-17 | confirmed | {{ variable }} syntax |

## Git, OpenSSH and sudo

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| GIT-CLONE | Git documentation, git-clone (GIT URLS section) | https://git-scm.com/docs/git-clone | 2026-12-17 | confirmed | user@host:path and ssh://user@host/path forms |
| GIT-OBJECTNAMES | Git documentation, glossary (object name, 40-hex SHA-1) | https://git-scm.com/docs/gitglossary | 2026-12-17 | confirmed | document only |
| SSH1 | OpenSSH ssh(1) manual page | https://man.openbsd.org/ssh | 2026-12-17 | confirmed | the `[user@]hostname` destination, in its description |
| SCP1 | OpenSSH scp(1) manual page | https://man.openbsd.org/scp | 2026-12-17 | confirmed | [user@]host:path |
| SSHKEYGEN1 | OpenSSH ssh-keygen(1) manual page | https://man.openbsd.org/ssh-keygen | 2026-12-17 | confirmed | document only |
| PROTOCOLKEY | OpenSSH PROTOCOL.key (openssh-key-v1 private key format) | https://cvsweb.openbsd.org/src/usr.bin/ssh/PROTOCOL.key?rev=HEAD&content-type=text/plain | 2026-12-17 | confirmed | the `openssh-key-v1` magic and binary structure; the BEGIN line is not in this document |
| SUDOERS5 | sudoers(5) manual page | https://www.sudo.ws/docs/man/sudoers.man/ | 2026-12-17 | confirmed | a section on the `PASSWD` and `NOPASSWD` tags (the exact `NOPASSWD:` syntax text was not captured) |

## Numbering, identity and payment bodies

| ID | Document | URL | Checked | Status | States |
|---|---|---|---|---|---|
| NANPA | NANPA (North American Numbering Plan Administrator) | https://nanpa.com/numbering/555-line-numbers | 2026-12-17 | not obtained | the publisher refuses automated access |
| OFCOM | Ofcom, UK National Telephone Numbering Plan, and its telephone numbers for drama use | https://www.ofcom.org.uk/phones-and-broadband/phone-numbers/numbers-for-drama | 2026-12-17 | confirmed | the drama number ranges |
| ARCEP | ARCEP, French national numbering plan | https://www.arcep.fr/la-regulation/grands-dossiers-thematiques-transverses/la-numerotation.html | 2026-12-17 | confirmed | 10-digit numbers, in a table of number ranges that start 01 to 09 (the table read by the coordinating agent on 2026-12-17) |
| DOT-INDIA | Department of Telecommunications (India), National Numbering Plan | https://dot.gov.in/national-numbering-plan-list | 2026-12-17 | not obtained | the list page loads, but the plan's PDF could not be reached |
| UIDAI-AADHAAR | UIDAI documentation of the Aadhaar number | https://uidai.gov.in/en/about-aadhaar | 2026-12-17 | confirmed | a 12-digit number; no check digit is mentioned |
| UIDAI-VID | UIDAI documentation of the Virtual ID (VID) | https://uidai.gov.in/en/authentication | 2026-12-17 | confirmed | a 16-digit Virtual ID |
| NPCI-UPI | NPCI UPI documentation of the virtual payment address | https://www.npci.org.in/uploads/UPI_Consolidated_Circular_0641e910f7.pdf | 2026-12-17 | not obtained | the publisher refuses automated access |
| EPFO-UAN | EPFO documentation of the Universal Account Number | https://www.epfindia.gov.in/site_docs/PDFs/UAN_PDFs/UAN_ForMembers/FAQ-Member-Ver1.1.pdf | 2026-12-17 | not obtained | the pages no longer exist |
| PAN | Income Tax Department (India), PAN structure | https://wm.incometaxindia.gov.in/w/how-pan-is-formed-and-how-it-gets-its-unique-identity- | 2026-12-17 | not obtained | the publisher refuses automated access |
| SSA-RANDOM | US Social Security Administration, "Social Security Number Randomization" | https://www.ssa.gov/employer/randomization.html | 2026-12-17 | not obtained | the publisher refuses automated access |
| PASSPORT-SEVA | Passport Seva (Government of India) documentation of the passport number | - | 2026-12-17 | not obtained | no page found states the number format |
| IANA-ROOT | IANA Root Zone Database | https://www.iana.org/domains/root/db | 2026-12-17 | confirmed | the list of top-level domains |

Totals: confirmed 104, not obtained 9, sold 1.
