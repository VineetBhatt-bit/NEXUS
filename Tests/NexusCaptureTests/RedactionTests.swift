// Copyright (c) 2026 Vineet Bhatt
//
// Regression corpus for screen-text redaction (audit finding CAP-1).
//
// Every token below is fake. Provider prefixes are assembled by string
// concatenation so that secret scanners do not flag this file.
import CoreGraphics
import XCTest
@testable import NexusCapture

final class RedactionTests: XCTestCase {
    // MARK: Lines that must be redacted

    /// Configuration and code lines whose value is a credential. `secret` is the
    /// part that must not survive redaction.
    private let credentialLines: [(line: String, secret: String)] = [
        ("OPENAI_API_KEY=not-a-real-value-1234", "not-a-real-value-1234"),
        ("DB_PASSWORD=hunter2-example", "hunter2-example"),
        ("AWS_SECRET_ACCESS_KEY=wJalrEXAMPLEKEYvalue1234", "wJalrEXAMPLEKEYvalue1234"),
        ("export STRIPE_SECRET_KEY=example-stripe-value", "example-stripe-value"),
        ("GITHUB_TOKEN: example-gh-value", "example-gh-value"),
        ("  JWT_SECRET = 'example-jwt-value'", "example-jwt-value"),
        ("db_password: example-db-value", "example-db-value"),
        ("openai_api_key: example9openai", "example9openai"),
        ("\"apiKey\": \"example-json-value\",", "example-json-value"),
        ("{\"name\": \"demo\", \"clientSecret\": \"example-inline-value\"}", "example-inline-value"),
        ("client_secret = \"example-client-value\"", "example-client-value"),
        ("const stripeSecret = \"fakeStripeSecret9x\";", "fakeStripeSecret9x"),
        ("let dbPassword = \"example-swift-value\"", "example-swift-value"),
        ("token := \"fakeGoToken9x\"", "fakeGoToken9x"),
        ("'password' => 'example-php-value',", "example-php-value"),
        ("x-api-key: example-header-value", "example-header-value"),
        // Found by the adversarial probe of the first fix.
        ("let apiKey: String = \"fakekey123abc\"", "fakekey123abc"),
        ("api_key: str = \"fakekey123abc\"", "fakekey123abc"),
        ("DB_PASSWORD_PROD=FakePw9xQ", "FakePw9xQ"),
        ("SECRET_KEY_BASE=fake9a8b7c6d5e4f", "fake9a8b7c6d5e4f"),
        ("SENDGRID_API_KEY=SG" + ".FakeAbc123Def456Ghi789.JklMno012Pqr345Stu678", "FakeAbc123Def456Ghi789"),
        ("app.config['SECRET_KEY'] = 'fakeflasksecret99'", "fakeflasksecret99"),
        ("os.environ[\"DB_PASSWORD\"] = \"FakePw9xQ\"", "FakePw9xQ"),
        ("PGPASSWORD=FakePw9xQ psql -h db -U app", "FakePw9xQ"),
        ("DBPassword: \"FakePw9xQ\",", "FakePw9xQ"),
        ("Cookie: sessionid=fake8f3k2j1h0g9f8e7d6c5b4a; csrftoken=fakeCsrf123", "fake8f3k2j1h0g9f8e7d6c5b4a"),
        ("\"body\": \"{\\\"password\\\":\\\"FakePw9xQ\\\",\\\"user\\\":\\\"admin\\\"}\"", "FakePw9xQ"),
        ("DB_PASSWORD=hunter", "hunter"),
        ("secretkey = \"fakeSecret123\"", "fakeSecret123"),
        ("COOKIE_KEY=fakeCookie123abc", "fakeCookie123abc"),
        ("APP_KEY=base64:FAKEaBcDeFgHiJkLmNoPqRsTuVwXyZ0123=", "FAKEaBcDeFgHiJkLmNoPq"),
        ("X-Auth-Key: fake0a1b2c3d4e5f6a7b8c9d", "fake0a1b2c3d4e5f6a7b8c9d"),
        ("pass: \"FakePw9xQ\"", "FakePw9xQ"),
        ("pwd = \"FakePw9xQ\"", "FakePw9xQ"),
        ("aws_session_token = FAKEIQoJb3JpZ2luX2VjEFakeFakeFake", "FAKEIQoJb3JpZ2luX2VjEFakeFakeFake"),
        ("JWT_SECRET=mysupersecret", "mysupersecret"),
        ("curl -H \"x-functions-key: FAKEfuncKey0123456789abcdef==\" https://fn.example.net/api/x", "FAKEfuncKey"),
        ("X-Vault-Token: fakeVaultToken9x", "fakeVaultToken9x"),
    ]

    /// Lines where only the credential part is hidden, keeping the rest readable.
    private let partialLines: [(line: String, expected: String)] = [
        ("DATABASE_URL=postgres://admin:FakePw9xQ@localhost:5432/appdb",
         "DATABASE_URL=postgres://admin:[redacted]@localhost:5432/appdb"),
        ("redis://:FakeRedisPw77@localhost:6379/0", "redis://:[redacted]@localhost:6379/0"),
        ("amqp://guest:Fake#Mq$88!@rabbitmq:5672/", "amqp://guest:[redacted]@rabbitmq:5672/"),
        ("curl -u admin:FakePw9xQ https://api.example.com/v1/me",
         "curl -u admin:[redacted] https://api.example.com/v1/me"),
        ("psql --password FakePw9xQ", "psql --password [redacted]"),
        ("mytool --api-key fakekey123abc --verbose", "mytool --api-key [redacted] --verbose"),
        ("https://api.example.com/v2/data?key=FakeKey9xQabc123&format=json",
         "https://api.example.com/v2/data?key=[redacted]&format=json"),
        ("CREATE USER 'app'@'localhost' IDENTIFIED BY 'FakePw9xQ';",
         "CREATE USER 'app'@'localhost' IDENTIFIED BY '[redacted]';"),
        ("CREATE USER app WITH PASSWORD 'FakePw9xQ';", "CREATE USER app WITH PASSWORD '[redacted]';"),
        ("ENV DB_PASSWORD FakePw9xQ", "ENV DB_PASSWORD [redacted]"),
        ("Your API key is fakekey123abc", "Your API key is [redacted]"),
        ("os.environ.setdefault(\"OPENAI_API_KEY\", \"fakekey123abc\")",
         "os.environ.setdefault(\"OPENAI_API_KEY\", \"[redacted]\")"),
        ("parser.add_argument(\"--token\", default=\"fakeTok123abc\")",
         "parser.add_argument(\"--token\", default=\"[redacted]\")"),
        ("https://hooks.slack." + "com/services/T0FAKE123/B0FAKE456/FakeAbcDefGhiJkl",
         "https://hooks.slack.com/services/[redacted]"),
    ]

    /// Provider token formats that must be removed wherever they appear.
    private var providerTokens: [String] {
        let body = "Ex4mpleEx4mpleEx4mpleEx4mple00"
        return [
            "sk_" + "live_" + body,                 // Stripe secret key
            "rk_" + "test_" + body,                 // Stripe restricted key
            "gsk_" + body,                          // Groq
            "hf_" + body,                           // Hugging Face
            "glpat-" + body,                        // GitLab
            "AIza" + "Sy" + body + "abc",           // Google API key
            "npm_" + body + "abcdef",               // npm
            "pypi-" + body,                         // PyPI
            "GOCSPX-" + body,                       // Google OAuth client secret
            "bot987654321:" + "AA" + body + "x",    // Telegram bot
            // Formats the original rules already covered (regression checks).
            "gh" + "p_" + body,                     // GitHub
            "sk-" + "proj-" + body,                 // OpenAI
            "AKIA" + "EXAMPLEEXAMPLE12",            // AWS access key ID
            "xox" + "b-" + "1234567890-example",    // Slack
        ]
    }

    // MARK: Lines that must be left exactly as they are

    /// Ordinary code and prose that mention credential words. Redacting these would
    /// damage the coding problems NEXUS AI is meant to help with.
    private let ordinaryLines = [
        "token_count = 3",
        "max_tokens = 1024",
        "tokens = text.split()",
        "next_token = tokens[i + 1]",
        "token = lexer.next()",
        "secret_number = random.randint(1, 100)",
        "def check_password(candidate):",
        "if password == expected:",
        "let token: String",
        "api_key = os.getenv(\"OPENAI_API_KEY\")",
        "token = process.env.GITHUB_TOKEN",
        "PRIMARY_KEY = \"id\"",
        "PWD=/tmp/project",
        "GITHUB_TOKEN_FILE=/run/secrets/token",
        "The access token expires after one hour.",
        "Explain how OAuth tokens are refreshed.",
        "Time complexity: O(log n)",
        "url = \"https://example.com/docs\"",
        // Code that passes credentials around without containing one.
        "self.password = password",
        "this.apiKey = apiKey;",
        "conn = psycopg2.connect(host=host, user=user, password=password)",
        "data = {\"username\": username, \"password\": password}",
        "const accessToken = await getAccessToken();",
        "const accessToken = session?.accessToken;",
        "password = input(\"Password: \")",
        "print(\"Password:\", password)",
        "cursor.execute(\"SELECT * FROM users WHERE username = ? AND password = ?\", (u, p))",
        "fn verify(password: &str, hash: &str) -> bool {",
        "password: Option<String>,",
        "    password: The password to validate.",
        "Input: password = \"IloveLe3tcode!\"",
        "curl -H \"Authorization: Bearer $TOKEN\" https://api.example.com/v1/users",
        "headers = {\"Authorization\": f\"Bearer {token}\"}",
        "export OPENAI_API_KEY=$OPENAI_API_KEY",
        "mytool --password-stdin",
        // Tokenizer, lexer and model configuration code.
        "token = '('",
        "next_token = \"IDENT\"",
        "special_tokens = {\"pad_token\": \"[PAD]\", \"eos_token\": \"</s>\"}",
        "EOS_TOKEN = 50256",
        "fetch(\"/api/login\", { method: \"POST\", credentials: \"include\" })",
        "min_password = 8",
        "user ALL=(ALL) NOPASSWD: ALL",
        "credentials: 'same-origin',",
        "GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json",
        "\"Authorization\": \"token {}\".format(gh_token)",
        "PLUS_TOKEN = \"+\"",
        "Reset your password today.",
        "if password and len(password) > 8:",
        "password = os.environ.get(\"DB_PASSWORD\", \"\")",
        "SELECT password FROM users WHERE id = 1",
        "currentAuthenticationToken = token",
        // Placeholders tell the reader what to fill in, so they are kept.
        "API_KEY=<your-key-here>",
        "PASSWORD=changeme",
    ]

    // MARK: Tests

    func testCredentialAssignmentsAreRedacted() {
        for (line, secret) in credentialLines {
            let result = ScreenPrivacy.redact(line)
            XCTAssertFalse(result.contains(secret), "Secret survived in: \(line) -> \(result)")
            XCTAssertTrue(result.contains("[redacted]"), "Nothing redacted in: \(line)")
        }
    }

    func testProviderTokensAreRedactedAnywhere() {
        for token in providerTokens {
            for line in ["Use the key \(token) for testing.", "KEY_VALUE \(token)", token] {
                let result = ScreenPrivacy.redact(line)
                XCTAssertFalse(result.contains(token), "Token survived: \(result)")
            }
        }
    }

    func testOnlyTheCredentialPartIsHiddenInUrlsAndFlags() {
        for (line, expected) in partialLines {
            XCTAssertEqual(ScreenPrivacy.redact(line), expected)
        }
    }

    func testOrdinaryCodeAndProseAreUnchanged() {
        for line in ordinaryLines {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "Ordinary line was altered")
        }
    }

    // MARK: Numbers, emails and Bearer tokens (CAP-2, CAP-17, CAP-18)

    /// Coding-problem and code lines that the digit, email and Bearer rules used to damage.
    private let numericAndSymbolLines = [
        // Constants, constraints and sample data (CAP-2).
        "MOD = 1000000007",
        "const int MOD = 1000000007;",
        "1 <= n <= 1000000000",
        "-1000000000 <= nums[i] <= 1000000000",
        "INT_MAX = 2147483647",
        "long long INF = 1000000000000000000LL;",
        "0 <= k <= 1000000000000000000",
        "Output: 2432902008176640000",
        "Output: \"121932631112635269\"",
        "Input: n = 0000000000001011",
        "10 20 30 40 50",
        "5 3 8 6 2 7 4 1 9 0",
        "Sample Input: 10 1 2 3 4 5 6 7 8 9 10",
        "1 1 1 1 1 1 1 1 1 1",
        "nums = [1000000000,1000000000,1000000000]",
        "for i in range(1000000000):",
        "dp = [0] * 1000000001",
        "x = 3.14159265358979",
        "e = 2.718281828459045",
        "\"exp\": 1732886400,",
        "created_at=1732886400123",
        "new Date(1700000000000)",
        "2024-11-29 14:03:22,123 ERROR Connection refused",
        "[2024-11-29 14:03:22] INFO server started on port 8080",
        "id: 550e8400-e29b-41d4-a716-446655440000",
        "ISBN 978-0-306-40615-7",
        // Matrix multiplication and git remotes (CAP-17).
        "attn = q @ k.transpose(-2, -1) / math.sqrt(d_k)",
        "scores = F.softmax(q @ k.mT, dim=-1)",
        "y = X @ np.linalg.inv(A)",
        "y = X@np.linalg.inv(A)",
        "out = x @ self.weight.T + self.bias",
        "git clone git@github.com:torvalds/linux.git",
        // Prose about Bearer authentication (CAP-18).
        "Bearer tokens are sent in the Authorization header.",
        "# Bearer authentication uses an access token in the header",
        "WWW-Authenticate: Bearer realm=\"api\"",
        "// Authorization: Bearer header is required",
        // Found by the second probe: dates, epochs and constants after phone-like words.
        "Last contact: 2024-11-29 10:30",
        "Contact updated 1732876200",
        "Cell value = 1000000007",
        "cell value: 2147483647",
        "Phone keypad: 0 1 2 3 4 5 6 7 8 9",
        // Compact timestamps, year rows and large answers are not card numbers.
        "INFO backup completed ts=20250606152558",
        "FY 2023 2024 2025 2026",
        "Output: 35184372088832 (2^45)",
        "13! = 6227020800",
        "x = (y +1000000007) % MOD",
        // Signed quantities and impossible North American numbers are not phones.
        "Profit: +12500000 USD",
        "memory delta +134217728 bytes",
        "diff --stat: +1234 -5678",
        "print(100-200-3000)",
        "x = 123.456.7890",
        "987-123-4567",
        "(123) 456-7890",
        // Code that uses @ and is not an email address.
        "if @user.save",
        "<button @click.prevent=\"submit\">Save</button>",
        "return x@self.weight + self.bias",
        "val res = this@MainActivity.resources",
        "ssh ubuntu@ec2-3-14-15-92.compute-1.amazonaws.com",
        "git clone ssh://git@github.com/octo/repo.git",
        "[root@web01.example.com ~]#",
        // Authorization code and documentation without a real credential.
        "headers = {\"Authorization\": \"Bearer \" + token}",
        "Authorization: Bearer TOKEN",
        "curl -H \"Authorization: Bearer ACCESS_TOKEN\" https://api.example.com/v1/me",
        "Description = \"Example: \\\"Authorization: Bearer {token}\\\"\",",
        "Configure Bearer AuthenticationScheme in Startup.cs",
        "uses Bearer OAuth2AccessToken under the hood",
        // Coding-problem examples whose test data is a phone number or an email address.
        "Input: s = \"+1 (800) 123-4567\"",
        "Input: s = \"LeetCode@LeetCode.com\"",
    ]

    /// Personal data and credentials that the narrower rules must still hide.
    private let numericAndSymbolSecrets: [(line: String, secret: String)] = [
        ("Card: 4111 1111 1111 1111", "4111 1111 1111 1111"),
        ("card=5555555555554444", "5555555555554444"),
        ("Amex 3782 822463 10005", "3782 822463 10005"),
        ("Call +91 98765 43210 after six", "98765 43210"),
        ("Phone: +1 (415) 555-0132", "555-0132"),
        ("Office (415) 555-0132", "555-0132"),
        ("Mobile: 9876543210", "9876543210"),
        ("Contact: 98765-43210", "98765-43210"),
        ("ada@example.org", "example.org"),
        ("Mail ada.lovelace+notes@mail.example.co.uk today", "ada.lovelace"),
        ("Write to ada@example.org.", "ada@example"),
        ("ada @example.org", "example.org"),
        ("auth: { user: 'devuser@example.com' }", "devuser"),
        ("curl -H 'X-Trace: 1' -H 'Authorization: Bearer " + "Ex4mpleTok3nValue0123456789'", "Ex4mpleTok3n"),
        // Found by the second probe.
        ("4111 1111 1111 1111 123", "4111 1111 1111 1111"),
        ("my card number is 4111 1111 1111 1111.", "4111 1111 1111 1111"),
        ("Diners 3056 930902 5904", "930902"),
        ("Call me at +91 98765 43210.", "98765 43210"),
        ("{\"phoneNumber\": \"9876543210\"}", "9876543210"),
        ("PHONE_NUMBER=9876543210", "9876543210"),
        ("Fax: 0135 234 5679", "234 5679"),
        ("reach me on 09876543210 after 6", "9876543210"),
        ("Rahul Sharma,rahul@college.ac.in,9876543210,Dehradun", "9876543210"),
        ("Rahul Sharma,rahul@college.ac.in,9876543210,Dehradun", "rahul@college"),
        ("US 1-415-555-0132", "555-0132"),
        ("US +1-415-555-0132x12", "555-0132"),
        ("https://wa.me/919876543210", "919876543210"),
        ("Pay to 9876543210@ybl", "9876543210"),
        ("rahul.sharma@example.com:Hunter2Rahul", "Hunter2Rahul"),
        ("rahul.sharma@example.com:Hunter2Rahul", "rahul.sharma"),
        ("请联系rahul.sharma@example.com获取", "rahul.sharma"),
        ("Aadhaar: 2345 6789 0124", "6789 0124"),
        ("2345 6789 0124", "6789 0124"),
        ("My aadhaar is 2345-6789-0123", "6789-0123"),
        ("IBAN: GB82 WEST 1234 5698 7654 32", "1234 5698"),
        ("DE89 3704 0044 0532 0130 00", "3704 0044"),
        ("A/c No: 12345678901234", "12345678901234"),
        ("Bearer 4f9c2e7a1b8d3c6", "4f9c2e7a1b8d3c6"),
        ("Bearer AbCdEfGhIjKlMnOp", "AbCdEfGhIjKlMnOp"),
        // National and international formats without a + or an English label.
        ("Dehradun office 0135-2345678", "2345678"),
        ("Delhi office 011-23456789", "23456789"),
        ("London (020) 7946 0958", "7946 0958"),
        ("UK mobile 07700 900123", "900123"),
        ("0044 7700 900123", "900123"),
        ("Paris 01 23 45 67 89", "45 67 89"),
        ("手机：13800138000", "13800138000"),
        ("Telefon: 030 12345678", "12345678"),
        ("Handy: 0151 23456789", "23456789"),
        ("Phone: (415) 555 0132", "555 0132"),
        ("Phone: 0091 98765 43210", "98765 43210"),
        // Cards next to letters, and a labelled card with a misread digit.
        ("No.4111111111111111", "4111111111111111"),
        ("card-4111111111111111", "4111111111111111"),
        ("Card: 4111 1111 1111 1112", "1111 1111 1112"),
        // Bank account and EPF UAN numbers, emails spaced by OCR, configuration braces.
        ("Bank account 123456789012, IFSC SBIN0001234", "123456789012"),
        ("UAN: 100123456789", "100123456789"),
        ("rahul.sharma @ example.com", "rahul.sharma"),
        ("PASSWORD={Fake9xQ}", "Fake9xQ"),
    ]

    func testOrdinaryNumbersEmailsAndBearerProseAreUnchanged() {
        for line in numericAndSymbolLines {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "Ordinary line was altered")
        }
    }

    func testDecoratorOnTheNextLineIsNotTreatedAsAnEmail() {
        let source = "        return x\n\n    @app.route(\"/users\")\n    def users():"
        XCTAssertEqual(ScreenPrivacy.redact(source), source)
        let prose = "Send the token as Bearer\ntoken in each request."
        XCTAssertEqual(ScreenPrivacy.redact(prose), prose)
    }

    func testPhonesCardsEmailsAndBearerTokensAreStillHidden() {
        for (line, secret) in numericAndSymbolSecrets {
            let result = ScreenPrivacy.redact(line)
            XCTAssertFalse(result.contains(secret), "Survived: \(line) -> \(result)")
        }
    }

    func testRedactionKeepsSurroundingLines() {
        let source = [
            "# settings",
            "DB_PASSWORD=hunter2-example",
            "DEBUG=true",
        ].joined(separator: "\n")
        XCTAssertEqual(ScreenPrivacy.redact(source), "# settings\n[redacted]\nDEBUG=true")
    }

    func testFrozenImageMaskCoversNewCredentialFormats() {
        let texts = [
            "def solve(nums):",
            "OPENAI_API_KEY=not-a-real-value-1234",
            "token_count = 3",
            "Groq key: " + "gsk_" + "Ex4mpleEx4mpleEx4mpleEx4mple00",
            "return answer",
        ]
        let lines = texts.enumerated().map { index, text in
            ScreenLine(text: text, bounds: CGRect(x: 0, y: index, width: 1, height: 1))
        }
        let masked = ScreenPrivacy.sensitiveBounds(in: lines).map(\.origin.y)
        XCTAssertEqual(masked, [1, 3])
    }

    // MARK: PGP and dashless key blocks, connection strings, plain Bearer values

    /// A fake 65-character line of key material, assembled so that secret scanners do not flag it.
    private func fakeKeyLine(_ number: Int) -> String {
        "Fak3" + "Line\(number)" + String(repeating: "Xy9+", count: 14)
    }

    private func armour(_ label: String, _ edge: String = "-----") -> (begin: String, end: String) {
        (edge + "BEGIN " + label + edge, edge + "END " + label + edge)
    }

    /// PGP private-key blocks (GAP-PEM-PGP) and private-key blocks whose dashes OCR dropped or
    /// changed (GAP-PEM-NODASH). Each must hide every key line.
    private var keyBlocks: [String] {
        let pgp = armour("PGP PRIVATE KEY BLOCK")
        let body = [fakeKeyLine(1), fakeKeyLine(2), "=Fk9Q"]
        return [
            ([pgp.begin, "Comment: offline backup", ""] + body + [pgp.end]).joined(separator: "\n"),
            // Cut off at the end of the region.
            ([pgp.begin, ""] + body.prefix(2)).joined(separator: "\n"),
            // One line with `\n` escapes, as in JSON.
            "{\"gpg\": \"" + ([pgp.begin, ""] + body + [pgp.end, ""]).joined(separator: "\\n") + "\"}",
            (["BEGIN RSA PRIVATE KEY"] + body.prefix(2) + ["END RSA PRIVATE KEY"]).joined(separator: "\n"),
            ([armour("PRIVATE KEY", "—————").begin] + body.prefix(2) + [armour("PRIVATE KEY", "—————").end])
                .joined(separator: "\n"),
            ([armour("OPENSSH PRIVATE KEY", "_____").begin] + body.prefix(2)).joined(separator: "\n"),
            (["–––––BEGIN PGP PRIVATE KEY BLOCK–––––", ""] + body).joined(separator: "\n"),
            // OCR added a stray symbol after the BEGIN line.
            (["BEGIN EC PRIVATE KEY |"] + body.prefix(2) + ["END EC PRIVATE KEY"]).joined(separator: "\n"),
        ]
    }

    /// Text that names key armour or holds public material, and must stay unchanged.
    private var keyLikeText: [String] {
        let pgp = armour("PGP PRIVATE KEY BLOCK")
        let public1 = armour("PGP PUBLIC KEY BLOCK")
        let signature = armour("PGP SIGNATURE")
        let certificate = armour("CERTIFICATE")
        let body = [fakeKeyLine(1), fakeKeyLine(2)]
        return [
            "// The importer expects \"" + pgp.begin + "\" as the first line.",
            ["if line == \"" + pgp.begin + "\":", "    inside = True", "elif line == \"" + pgp.end + "\":",
             "    inside = False"].joined(separator: "\n"),
            ([public1.begin, ""] + body + [public1.end]).joined(separator: "\n"),
            ([signature.begin, ""] + body + [signature.end]).joined(separator: "\n"),
            ([certificate.begin] + body + [certificate.end]).joined(separator: "\n"),
            "A PEM file starts with a BEGIN RSA PRIVATE KEY line and ends with an END line.",
            "The header reads\nBEGIN RSA PRIVATE KEY\nfollowed by the base64 body and the END line.",
            "BEGIN TRANSACTION;\nUPDATE accounts SET balance = balance - 100 WHERE id = 1;\nCOMMIT;",
            "# begin private key handling\nkey_bytes = load_key(path)",
            "// BEGIN RSA PRIVATE KEY\nlet header = pemHeader(for: .rsa)",
            "BEGIN PRIVATE KEY\nconvertToPkcs8Format",
            "if line == \"BEGIN RSA PRIVATE KEY\":\n    in_key = True\n    continue",
            // A commit ID is hexadecimal, not key material.
            ["commit 2fd4e1c67a2d28fced849ee1bb76e7391b93eb12", "    Detect BEGIN RSA PRIVATE KEY",
             "commit 9c1185a5c5e9fc54612808977ee8f548b2258d31", "    Add the linter"].joined(separator: "\n"),
            // The BEGIN words sit inside a sentence, so the base64 data after it is not a key.
            "The fixture names BEGIN RSA PRIVATE KEY only in this sentence.\n" + fakeKeyLine(3),
        ]
    }

    func testPgpAndDashlessPrivateKeyBlocksAreHidden() {
        for block in keyBlocks {
            let result = ScreenPrivacy.redact(block)
            for number in 1...2 {
                XCTAssertFalse(result.contains(fakeKeyLine(number)), "Key line survived: \(block) -> \(result)")
            }
            XCTAssertFalse(result.contains("Fk9Q"), "Checksum survived: \(block) -> \(result)")
        }
    }

    func testABeginLineInProseDoesNotHideALaterKeyBlockFromTheRule() {
        // The first BEGIN line has no key material after it. Checking it must not use up the
        // text up to the real block's END line, or the real block would never be checked.
        let source = (["Checklist", "BEGIN RSA PRIVATE KEY", "must be the first line of the file."]
            + (1...7).map { "(\($0)) see the guide" }
            + ["BEGIN RSA PRIVATE KEY", fakeKeyLine(1), fakeKeyLine(2), "END RSA PRIVATE KEY", "Done."])
            .joined(separator: "\n")
        let result = ScreenPrivacy.redact(source)
        XCTAssertFalse(result.contains(fakeKeyLine(1)), "Key line survived: \(result)")
        XCTAssertTrue(result.hasPrefix("Checklist\nBEGIN RSA PRIVATE KEY\nmust be the first line"), result)
        XCTAssertTrue(result.hasSuffix("\nDone."), result)
    }

    func testCompletePgpArmourIsHiddenWhenOCRDamagedTheKeyLines() {
        let pgp = armour("PGP PRIVATE KEY BLOCK")
        // OCR read every `+` as `,`, so no line looks like key material; only the armour marks the block.
        let damaged = [fakeKeyLine(1), fakeKeyLine(2)].map { $0.replacingOccurrences(of: "+", with: ",") }
        let result = ScreenPrivacy.redact(([pgp.begin, ""] + damaged + [pgp.end]).joined(separator: "\n"))
        for line in damaged {
            XCTAssertFalse(result.contains(line), "Key line survived: \(result)")
        }
    }

    func testTextAfterAPgpBlockIsKept() {
        let pgp = armour("PGP PRIVATE KEY BLOCK")
        let source = ["Import this, then delete it.", pgp.begin, "", fakeKeyLine(1), pgp.end, "Thanks!"]
            .joined(separator: "\n")
        XCTAssertEqual(ScreenPrivacy.redact(source), "Import this, then delete it.\n[redacted]\nThanks!")
    }

    func testKeyArmourInProseCodeAndPublicBlocksIsUnchanged() {
        for text in keyLikeText {
            XCTAssertEqual(ScreenPrivacy.redact(text), text, "Key-like text was altered")
        }
    }

    func testFrozenImageMaskCoversADashlessKeyBlock() {
        let texts = ["Recognised from a photo", "BEGIN RSA PRIVATE KEY", fakeKeyLine(1), fakeKeyLine(2),
                     "END RSA PRIVATE KEY", "Next slide"]
        let lines = texts.enumerated().map { index, text in
            ScreenLine(text: text, bounds: CGRect(x: 0, y: index, width: 1, height: 1))
        }
        XCTAssertEqual(ScreenPrivacy.sensitiveBounds(in: lines).map(\.origin.y), [1, 2, 3, 4])
    }

    /// Connection strings (GAP-CONNSTRING-PASSWORD): only the password value is hidden.
    private var connectionStrings: [(line: String, expected: String)] {
        let value = "Tang3rine" + "_42"
        return [
            ("Data Source=sqlprod01;Initial Catalog=Ledger;User ID=ledger_svc;Password=" + value + ";",
             "Data Source=sqlprod01;Initial Catalog=Ledger;User ID=ledger_svc;Password=[redacted];"),
            ("Server=tcp:db.example.test,1433;Database=hr;Uid=hr_ro;Pwd=" + value + ";Encrypt=True;",
             "Server=tcp:db.example.test,1433;Database=hr;Uid=hr_ro;Pwd=[redacted];Encrypt=True;"),
            ("Host=pg;Port=5432;Username=svc;Password=" + "lowercase" + "only",
             "Host=pg;Port=5432;Username=svc;Password=[redacted]"),
            ("Server=db; Database=app; User Id=app; Password=" + value + "; Pooling=true",
             "Server=db; Database=app; User Id=app; Password=[redacted]; Pooling=true"),
            ("jdbc:sqlserver://db.example.test:1433;databaseName=sales;user=sa;password=" + value + ";",
             "jdbc:sqlserver://db.example.test:1433;databaseName=sales;user=sa;password=[redacted];"),
            ("Driver={ODBC Driver 18 for SQL Server};Server=db;Uid=etl;Pwd={" + "p@ss;" + "w0rd};",
             "Driver={ODBC Driver 18 for SQL Server};Server=db;Uid=etl;Pwd=[redacted];"),
        ]
    }

    /// Code and documentation that mention a connection-string password but hold none.
    private let connectionStringCode = [
        "conn = pyodbc.connect(server=srv, database=db, uid=user, pwd=password)",
        "var cs = $\"Server={host};Database={db};User Id={user};Password={pwd};\";",
        "var cs = \"Server=db;Database=app;User Id=app;Password=\" + password + \";\";",
        "Server=db;Database=app;Integrated Security=SSPI;",
        "Server=db;Database=app;Password=;",
        "Server=myServerAddress;Database=myDataBase;User Id=myUsername;Password=myPassword;",
        "Server=db;User Id=app;Password=$(DB_PASS);",
        "Server=db;User Id=app;Password=%DB_PASSWORD%;",
        "Server=db;Database=app;User Id=app;Password=********;",
        "Server=db;Database=app;User Id=app;Password=<your password>;",
        "Server=db;Database=app;User Id=app;Password=/run/secrets/db;",
        "user=u;password=getPassword();",
        "String password=getPassword();",
        "if (reset) password=defaultPw;",
        "The Password field must be set in the connection string.",
    ]

    func testConnectionStringPasswordsAreHidden() {
        for (line, expected) in connectionStrings {
            XCTAssertEqual(ScreenPrivacy.redact(line), expected)
        }
    }

    func testConnectionStringCodeIsUnchanged() {
        for line in connectionStringCode {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "Ordinary line was altered")
        }
    }

    /// Bearer values of only lower-case letters or only digits (GAP-BEARER-PLAIN).
    private var plainBearerValues: [(line: String, expected: String)] {
        [
            ("the proxy forwards Bearer " + "qwertyuiop" + "asdfghjklz" + " to upstream",
             "the proxy forwards Bearer [redacted] to upstream"),
            ("The kiosk sends Bearer " + "4821" + "3977" + " on each sync.",
             "The kiosk sends Bearer [redacted] on each sync."),
            ("BEARER " + "zxcvbnmlkj" + "hgfdsapoiu" + ".", "BEARER [redacted]."),
            ("Bearer\t" + "7319", "Bearer\t[redacted]"),
        ]
    }

    /// Prose and code with a short lower-case word, a short number or no value after "Bearer".
    private let bearerProse = [
        "Bearer tokens are short-lived; rotate them hourly.",
        "the Bearer authentication scheme (RFC 6750)",
        "send the bearer credentials with every request",
        "request.setValue(\"Bearer \\(token)\", forHTTPHeaderField: \"Authorization\")",
        "Authorization: Bearer token",
        "Authorization: Bearer \\(token)",
        "WWW-Authenticate: Bearer realm=\"payments\", error=\"invalid_token\"",
        "the default EPS bearer 5 carries QCI 9 traffic",
        "Bearer 401 errors mean the token expired",
        "Use Bearer xxxxxxxxxxxxxxxxxxxx in the examples",
        "bearer bonds were abolished in 1982",
        "token = \"Bearer \" + accessToken",
    ]

    func testLowerCaseAndDigitBearerValuesAreHidden() {
        for (line, expected) in plainBearerValues {
            XCTAssertEqual(ScreenPrivacy.redact(line), expected)
        }
    }

    func testBearerProseWithShortWordsIsUnchanged() {
        for line in bearerProse {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "Ordinary line was altered")
        }
    }

    // MARK: Review fixes of the 2026-12-31 rules

    /// Connection strings split over lines, or written with spaces around `=` (review finding F1). Only the
    /// password value is hidden.
    private var splitAndSpacedConnectionStrings: [(line: String, expected: String)] {
        let value = "Tang3rine" + "_42"
        return [
            ("Server=h;\nDatabase=d;\nUser Id=u;\nPassword=" + value + ";",
             "Server=h;\nDatabase=d;\nUser Id=u;\nPassword=[redacted];"),
            ("User Id=u;\nPassword=" + value + ";\nServer=h;", "User Id=u;\nPassword=[redacted];\nServer=h;"),
            // The last pair, without a `;` of its own.
            ("Server=db;\nUser Id=app;\nPassword=" + value, "Server=db;\nUser Id=app;\nPassword=[redacted]"),
            // An editor wrapped the string, so the keys are on the line above.
            ("\"Default\": \"Server=tcp:db.example.test,1433;Initial Catalog=hr;User ID=hr_ro;\nPwd=" + value
                + ";Encrypt=True;\"",
             "\"Default\": \"Server=tcp:db.example.test,1433;Initial Catalog=hr;User ID=hr_ro;\n"
                + "Pwd=[redacted];Encrypt=True;\""),
            ("Server=h;Database=d;Password = " + value + ";", "Server=h;Database=d;Password = [redacted];"),
            ("Server = db; Database = app; User Id = sa; Password = " + value + ";",
             "Server = db; Database = app; User Id = sa; Password = [redacted];"),
        ]
    }

    /// Code that sets credential-named variables over several lines or with spaces, and holds no connection
    /// string (F1: closing the leaks must not damage code).
    private let connectionLikeCode = [
        "host = h;\nuser = u;\npassword = pw;",
        "const host = h;\nconst user = u;\nconst password = pw;",
        "host=h;\nif (reset) password=defaultPw;",
        "host = h; password = pw;",
        "String user = u; String host = h; String password = p;",
        "user = getUser();\nhost = getHost();\npassword = getPassword();",
        "if (password == expected) { host = h; }",
        // A blank line ends the string, so keys above it do not count.
        "Server=db;\nUser Id=app;\n\npassword=pw;",
    ]

    /// References and code as a connection string's password stay visible, and whole (F2).
    private let connectionStringReferences = [
        "Server=h;Database=d;Password=config.password;",
        "Server=h;Database=d;Password=settings.DbPassword;",
        "Server=h;Database=d;Password=os.environ[\"X\"];",
        "Server=h;Database=d;Password=cfg[\"pw\"];",
        "Server=h;Database=d;Password=cfg['pw'];",
        "Server=h;Database=d;Pwd=secrets[0];",
        "Server=h;Database=d;Pwd=os.getenv(\"DB_PWD\");",
        "Server=h;Database=d;Password=this.dbPassword;",
    ]

    /// Passwords whose characters include quotes or brackets are hidden whole (F2: never cut mid-token), and a
    /// quote that closes the surrounding string stays.
    private var wholeConnectionStringValues: [(line: String, expected: String)] {
        [
            ("Server=db;Uid=etl;Pwd=" + "hunter\"s" + ";", "Server=db;Uid=etl;Pwd=[redacted];"),
            ("Server=db;Uid=etl;Pwd=" + "P@ss(w0rd)" + ";", "Server=db;Uid=etl;Pwd=[redacted];"),
            ("connect(\"Driver={x};Server=db;Uid=etl;Pwd=" + "hunter" + "\")",
             "connect(\"Driver={x};Server=db;Uid=etl;Pwd=[redacted]\")"),
        ]
    }

    func testConnectionStringsSplitOverLinesOrWithSpacesAreHidden() {
        for (line, expected) in splitAndSpacedConnectionStrings {
            XCTAssertEqual(ScreenPrivacy.redact(line), expected)
        }
    }

    func testCodeLikeAConnectionStringOverLinesIsUnchanged() {
        for line in connectionLikeCode {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "Ordinary line was altered")
        }
    }

    func testReferencesAsAConnectionStringPasswordStayWhole() {
        for line in connectionStringReferences {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "A reference was hidden or cut")
        }
    }

    func testConnectionStringPasswordsAreHiddenWhole() {
        for (line, expected) in wholeConnectionStringValues {
            XCTAssertEqual(ScreenPrivacy.redact(line), expected)
        }
    }

    /// A dashless key block whose only key line OCR broke with spaces into runs shorter than 32 (F3).
    private var spacedKeyBlocks: [(block: String, pieces: [String])] {
        let line = fakeKeyLine(4)
        let twoPieces = [String(line.prefix(30)), String(line.dropFirst(30).prefix(21))]
        let threePieces = [String(line.prefix(25)), String(line.dropFirst(25).prefix(20)), String(line.dropFirst(45))]
        return [
            (["BEGIN RSA PRIVATE KEY", twoPieces.joined(separator: " "), "END RSA PRIVATE KEY"]
                .joined(separator: "\n"), twoPieces),
            (["BEGIN PRIVATE KEY", threePieces.joined(separator: " "), "END PRIVATE KEY", "Done."]
                .joined(separator: "\n"), threePieces),
        ]
    }

    /// Lines after a dashless BEGIN line that OCR could have spaced but that are not key material (F3):
    /// identifiers, words, a commit ID, a hexadecimal fingerprint and upper-case names.
    private let spacedNonKeyLines = [
        "BEGIN RSA PRIVATE KEY\nconvertToPkcs8FormatAndValidate theKeyMaterial",
        "BEGIN PRIVATE KEY\nloadPkcs8Key fromPemString2024 andValidateIt",
        "BEGIN PRIVATE KEY\nCommit 2FD4E1C67A2D28FCED849EE1BB76E7391B93EB12",
        "BEGIN EC PRIVATE KEY\nSHA256 Fingerprint 9F86D081884C7D659A2FEAA0C55AD015",
        "BEGIN PRIVATE KEY\nAWS4HMACSHA256 Credential AKIDEXAMPLE20150830",
        "BEGIN PRIVATE KEY\nRun XCTest on macOS14 With Swift6 And Xcode16 Today",
        "BEGIN RSA PRIVATE KEY\nThe Base64 Body Follows Here In Your File",
    ]

    func testKeyLinesThatOCRBrokeWithSpacesAreHidden() {
        for (block, pieces) in spacedKeyBlocks {
            let result = ScreenPrivacy.redact(block)
            for piece in pieces {
                XCTAssertFalse(result.contains(piece), "Key text survived: \(block) -> \(result)")
            }
        }
        XCTAssertTrue(ScreenPrivacy.redact(spacedKeyBlocks[1].block).hasSuffix("\nDone."))
    }

    func testDashlessKeyBlocksWithCRLFLineBreaksAreHidden() {
        // Swift reads "\r\n" as one character, so the key-body check once found no lines in CRLF text.
        let spaced = spacedKeyBlocks[0].pieces.joined(separator: " ")
        let blocks = [
            ["BEGIN RSA PRIVATE KEY", fakeKeyLine(1), fakeKeyLine(2), "END RSA PRIVATE KEY"],
            ["BEGIN PRIVATE KEY", spaced, "END PRIVATE KEY"],
        ]
        for lines in blocks {
            let result = ScreenPrivacy.redact(lines.joined(separator: "\r\n"))
            XCTAssertEqual(result, "[redacted]", "CRLF key block survived: \(result.debugDescription)")
        }
        let prose = ["The header reads", "BEGIN RSA PRIVATE KEY", "followed by the base64 body and the END line."]
            .joined(separator: "\r\n")
        XCTAssertEqual(ScreenPrivacy.redact(prose), prose, "CRLF prose was altered")
    }

    func testSpacedLinesThatAreNotKeyMaterialAreUnchanged() {
        for text in spacedNonKeyLines {
            XCTAssertEqual(ScreenPrivacy.redact(text), text, "Key-like text was altered")
        }
    }

    /// Bearer values with dotted parts, and after `Bearer:` (F4).
    private var dottedAndColonBearerValues: [(line: String, expected: String)] {
        [
            ("Bearer " + "abcdefghij" + "klmnop" + ".qrstuv", "Bearer [redacted]"),
            ("the proxy logs Bearer " + "zxcvbnmlkj" + "hgfdsapoiu" + ".mnbvc.x9 today",
             "the proxy logs Bearer [redacted] today"),
            ("the proxy logs Bearer: " + "qwertyuiop" + "asdfghjklzxc", "the proxy logs Bearer: [redacted]"),
            ("bearer:" + "Ab3dEf6hIj" + "9kLm2nOp", "bearer:[redacted]"),
        ]
    }

    /// "Bearer:" in prose and configuration, and values that only look dotted, stay readable (F4).
    private let bearerColonProse = [
        "Bearer: a token type defined in RFC 6750",
        "Bearer: see the scheme in section 2.1",
        "Bearer: <token>",
        "token_type: Bearer",
        "    bearerAuth:\n      type: http\n      scheme: bearer\n      bearerFormat: JWT",
        "Bearer authentication.md describes the scheme",
        "Bearer 2024.1 release notes",
        "the EPS bearer: telecommunications-grade QoS",
    ]

    func testDottedAndColonBearerValuesAreHidden() {
        for (line, expected) in dottedAndColonBearerValues {
            XCTAssertEqual(ScreenPrivacy.redact(line), expected)
        }
    }

    func testBearerColonProseIsUnchanged() {
        for line in bearerColonProse {
            XCTAssertEqual(ScreenPrivacy.redact(line), line, "Ordinary line was altered")
        }
    }

    // MARK: Long runs

    /// Inputs of `characters` characters that once took time growing with the square of their length: the PEM
    /// rule and the `email:password` rule tried a run from each of its characters and rescanned the rest of
    /// it each time (12,000 hyphens took about 5.4 s, 12,000 underscores or letters about 1.5 s).
    private var longRuns: [(label: String, make: (Int) -> String)] {
        let key = fakeKeyLine(1)
        return [
            ("hyphens", { String(repeating: "-", count: $0) }),
            ("underscores", { String(repeating: "_", count: $0) }),
            ("letters without @", { String(repeating: "a", count: $0) }),
            ("hyphens in an open key block", {
                "-----BEGIN RSA PRIVATE KEY-----\n" + key + "\n" + String(repeating: "-", count: $0)
            }),
        ]
    }

    func testLongRunsTakeTimeInProportionToTheirLength() {
        for (label, make) in longRuns {
            let small = make(2_000)
            let large = make(8_000)
            if label == "hyphens in an open key block" {
                XCTAssertEqual(ScreenPrivacy.redact(large), "[redacted]", "Control: the block is hidden")
            } else {
                XCTAssertEqual(ScreenPrivacy.redact(large), large, "Control: nothing in the run is hidden")
            }
            assertLinearGrowth("ScreenPrivacy.redact, \(label)", small: small, large: large)
        }
    }

    /// Fails when `large`, 4 times the length of `small`, takes more than 8 times as long to redact: the rule of
    /// GrowthGuard (NexusIntelligenceTests, HotPathSupport.swift), which that target does not share. Each attempt
    /// keeps the best of 5 alternating timings of each input, repeating fast work to at least 2 ms a sample;
    /// the check fails only when all 3 attempts are over the limit, so a burst of load does not fail it.
    private func assertLinearGrowth(_ label: String, small: String, large: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        let clock = ContinuousClock()
        func seconds(_ text: String, repeats: Int) -> Double {
            let start = clock.now
            for _ in 0..<repeats {
                _ = ScreenPrivacy.redact(text)
            }
            let elapsed = (clock.now - start).components
            return Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        }
        _ = seconds(large, repeats: 1)
        let once = seconds(small, repeats: 1)
        let repeats = Int(min(10_000, max(1, (0.002 / max(once, 1e-9)).rounded(.up))))
        var ratios: [Double] = []
        for _ in 0..<3 {
            var bestSmall = Double.infinity
            var bestLarge = Double.infinity
            for sample in 0..<5 {
                if sample.isMultiple(of: 2) {
                    bestSmall = min(bestSmall, seconds(small, repeats: repeats))
                    bestLarge = min(bestLarge, seconds(large, repeats: repeats))
                } else {
                    bestLarge = min(bestLarge, seconds(large, repeats: repeats))
                    bestSmall = min(bestSmall, seconds(small, repeats: repeats))
                }
            }
            ratios.append(bestLarge / max(bestSmall, 1e-9))
            if ratios.last! <= 8 {
                break
            }
        }
        let shown = ratios.map { String(format: "%.2f", $0) }.joined(separator: ", ")
        print("NEXUS-GROWTH \(label): 4x input, best-time ratio \(shown) (limit 8.0, \(repeats) runs per sample)")
        XCTAssertTrue(ratios.contains { $0 <= 8 }, "\(label): 4x the input took \(shown) times as long",
                      file: file, line: line)
    }
}
