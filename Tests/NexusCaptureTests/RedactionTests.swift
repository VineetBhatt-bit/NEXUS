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
}
