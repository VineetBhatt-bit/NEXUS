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
        ("https://hooks.slack.com/services/T0FAKE123/B0FAKE456/FakeAbcDefGhiJkl",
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
