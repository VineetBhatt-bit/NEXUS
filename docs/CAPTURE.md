# Capture and privacy preview

NEXUS AI processes microphone and selected-screen data on this Mac. Capture begins when the user selects a capture control. For a live interview, obtain the participants’ permission before starting. macOS displays its own sharing controls, and the application's toolbar shows whether any capture is on. It does not yet show which sources are active.

The floating answer panel (Session > Show Answer Panel) shows the same indicator, the newest four lines of the live transcript and the Live page's answer. It is an ordinary window: another app's share or recording of the display it is on includes it, and a share of another display, or of a single other window or application, leaves it out, like any other window that was not chosen. A real share has not been checked yet. NEXUS AI's own picker does not offer the app's windows. Whether choosing a whole display in NEXUS AI makes its screen text include the text of the panel or the studio is not known yet; it is on the on-screen checklist.

## Microphone and system audio

Microphone samples come from AVAudioEngine. Voice processing enables system echo cancellation and noise suppression when the active audio interface supports it. The app requests the minimum available ducking of other audio. ScreenCaptureKit supplies a separate mono system-audio stream for the selected source when the user enables that option. The app excludes its own system audio. A display selection can include sound from many applications, so select the narrowest suitable source.

The audio pipeline keeps up to eight pending packets per input, tracks the signal level, retains a short pre-roll, and ends an utterance after about one second of quiet, in silence or in steady noise. Background noise whose level keeps changing is never learned as the room level, so when it is loud enough to count as speech it can hold the gate open until the forty-second cap (CAP-3). The gate learns a steady room level during capture, including while an utterance is open. A new speech onset must persist for 35 ms. A forty-second maximum segment bounds continuous speech. The Apple Speech recognizer provides partial revisions and final transcriptions with technical vocabulary hints. Question detection (`SpokenQuestionDetector`) reads the words of a line, never its intonation. It takes a line for a question when it holds a question mark that ends a word; a Hindi or Hinglish request such as बताइए, समझाओ or "batao"; a Hindi or Hinglish question word anywhere in its sentence, such as क्यों in "यह धीमा क्यों है" or "kaise", unless it sits in a reported clause ("मुझे नहीं पता कि…", "main dekhta hoon kaise…") or means "because"; a tag such as ", right", "isn't it" or "है ना" after a statement; an English interview prompt such as "Explain…", "Walk me through…", "Tell me about…" or "Design a…"; or an English question word or auxiliary verb that opens a clause ("How would you…", "Is it…"). Fillers such as "so", "okay" and "अच्छा" are skipped. A reported clause ends with its sentence, so "मुझे नहीं पता। आप इसे कैसे करेंगे" is a question. An acknowledgement before a tag is no statement ("Yes, correct", "Okay, right"); a prompt verb after "and", "then" or "but" in a later clause continues the speaker's own sentence ("We'll code it up, then explain the result"); "Which is fine" is a comment; and after "now", "then", "next", "also", "well" or "right" an auxiliary needs a pronoun subject, so "Now is the time to scale" is a statement and "Now is the array sorted", without a comma, is missed. A question asked by tone alone is missed in any language.

Stopping a pending capture invalidates the request, including while a macOS permission dialog is open. Both the Speech and Microphone permissions must be granted for microphone transcription. Each requested recognizer must report that it supports on-device recognition and the request enforces the on-device flag. Enabled locales depend on Apple’s installed language assets and device support. Automatic mode tries installed English and Hindi recognizers on each utterance. Interim word coverage and Apple’s final segment confidences determine which result to display. Transcript labels name the source, not the language. The language of each recognized update is identified separately on this Mac (Apple's `NLLanguageRecognizer`, or the recognizer's locale when it finds none); the capture controller keeps only the newest, and the app does not show it. Code-switching within a single utterance and recognition accuracy for proper nouns require speaker testing. Source labels distinguish microphone input from system audio. Several voices sharing one source receive the same label. [Apple Speech on-device recognition](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition)

## Pause and resume

"Pause mic" and "Pause sharing" appear on the Live page while a source runs. Pausing stops the audio engine, or the ScreenCaptureKit stream and its system audio, so nothing is recorded or read; the transcript is kept, and the paused source shows "Paused". Pausing the screen clears its screen text and a frozen image, so nothing hidden can be attached, and keeps the chosen source, so "Resume sharing" reads it again without the picker. The kept transcript includes the lines already heard from system audio, and they can still be attached while sharing is paused; the status line says so. Ending the session clears them. A resume uses the Live page's current speech language and system-audio switch. Resuming needs the session's consent, like starting: withdrawing consent or ending the session stops paused sources too, and granting consent again resumes nothing. "Stop mic" and "Stop sharing" end a paused source. A request still waiting for a permission prompt or the picker can be cancelled, not paused. Whether a resumed share always reads the same source without asking again has not been checked on a real share.

## Selected-screen content

Choose one window, application, or display in the macOS system picker. Frames are limited to a maximum edge of 2,560 pixels and to the rate chosen on the Screen analysis card of the Privacy page (the same card in the Settings window and in the studio): twice a second (the default), every second, or every 2 seconds. A slower rate uses less energy, and the screen text takes longer to change. A change is also sent to a stream that is running, one change at a time and always ending at the latest choice; a change made while a stream is starting is sent once it runs. If the stream refuses a change, it keeps its rate and the status line says the new rate applies when screen analysis starts again. None of this has yet been checked on a real share. Vision recognizes text within the selected normalized region. Frames with identical pixels inside that region skip OCR, including when content outside the region changes; other frames are paced as described below. The app clears its old preview immediately when the region changes and rejects results from earlier regions and sessions. The latest frame is held in memory so a static document can be cropped again without changing windows. [Apple content sharing picker](https://developer.apple.com/documentation/screencapturekit/sccontentsharingpicker)

**Change detection and OCR pacing** (`FrameChange.swift`, `OCRPacing.swift` in `Sources/NexusCapture`):

- A frame that differs from the one read last is compared with it on a coarse grayscale grid: the mean brightness of each 4 × 4-pixel cell, grouped into at most 32 × 32 tiles. A tile has changed when any of its cells moved by more than 10 of 255 levels, so noise that averages out within a cell changes no tile.
- A large change, at least half a percent of the tiles and always at least one, is read at the chosen rate. Across a whole display that is about one line of code; in a small region, any visible change.
- A smaller change, such as a blinking caret, a ticking clock or one changed character, or one that changes no tile, is still read, later: each such read doubles the wait for the next, up to 4 seconds after the previous read. A large change returns small changes to the chosen rate.
- No read comes sooner than the chosen interval after the previous one, even while the stream still runs at an older rate, after a failed read, or when the shared content returns after being unavailable. Only a region the user selects is read at once, as before.
- A held-back change is checked again when it is due, because ScreenCaptureKit sends no new frame while the screen stays still.
- Until a held-back frame is read, a frozen image shows the frame read last, so its masks match its pixels. That frame can be up to about 4 seconds older than the screen. While a change waits, the analyzer keeps its own copy of the read crop rather than ScreenCaptureKit's buffer, so the stream keeps its spare buffers (`queueDepth` is 3, and the channel holds the newest frame).
- A screen that keeps changing, such as meeting video inside the selected area, is still read at the chosen rate; select a narrower region.

The pacing is tested only on generated frames. Its thresholds, the OCR runs it saves, the delay it adds and the time the grid takes on a 2,560-pixel frame have not been measured on a real share.

The preview includes OCR text and inferred indicators for programming languages, compiler diagnostics, problem statements, and aligned table rows. `ScreenTextClassifier` names the likely language from weighted markers and recognizes compiler and linker errors and stack traces in the formats of Swift, Python, Java, JavaScript and TypeScript, Rust, Go, C and C++, such as "Python stack trace" or "Rust compiler error". It reads the redacted text, and at most the first 1,000 characters of each line, with each run of blanks read as one space: several of its patterns backtracked in cubic time over a long run of blanks (about 4.5 s for one line of 1,000 spaces), so recognized text cannot stall it. Language, diagnostic and table labels are heuristic. For a graph or diagram, a user can freeze the region, review the image and attach it to a model with vision support. A still is cropped to the selected region, scaled to a maximum edge of 1,280 pixels and encoded as a JPEG of at most 512,000 bytes.

Before the preview reaches the app, the text is redacted (`Sources/NexusCapture/ScreenPrivacy.swift`). Five kinds of content are hidden:

- **Known token formats:** GitHub, OpenAI, Stripe, Groq, Hugging Face, GitLab, Google, AWS, Slack, npm, PyPI, SendGrid, Vault, JWTs, Bearer tokens that look generated, Bearer values of 16 or more lower-case letters (with any `.xxx` parts after them) or of 4 or more digits, and webhook URLs. A Bearer value is found after `Bearer` and spaces or after `Bearer:`.
- **Private-key blocks:** PEM private-key blocks, including blocks cut off at the end of the region; PGP private-key blocks (`BEGIN PGP PRIVATE KEY BLOCK`); and private-key blocks whose BEGIN line has lost or changed its dashes (`BEGIN RSA PRIVATE KEY`, em dashes, underscores), when only dashes and at most three stray symbols follow the label on that line and key material follows within eight lines. Key material is a line of base64 characters with an unbroken run of 32 or more, or a line that OCR broke with spaces into at most four pieces holding 40 or more characters in all, with a digit, at least a quarter of the letters in each case, and both cases in every piece of 12 or more.
- **Credential values in place:** URL passwords, credential command-line flags, query-string keys, `IDENTIFIED BY` clauses, `email:password` lines, and `Password=` or `Pwd=` values in connection strings:
  - the pair is joined to the rest by `;`, and another key such as `Server=`, `Host=`, `Database=` or `User Id=` is on the same line;
  - a string split over lines and written without spaces around `=` counts a key up to three lines above or below the password, but not past a blank line; there the password pair must start its line or follow a `;`, and a neighbour's key pair must start its line or follow a `;` and end with one;
  - with spaces around the password's `=` (`Password = …`), two other keys must be on its line, and the pair must start the line or follow a `;` or a quote;
  - the value is hidden whole, up to `;` or a space, quotes and brackets included; a quote or bracket that closes the surrounding string stays visible;
  - references, placeholders, `<…>`, paths, calls, subscripts and dotted names (`$(DB_PASS)`, `getPassword()`, `os.environ["X"]`, `config.password`) stay visible, whole.
- **Whole lines that assign a credential:** `.env`, YAML, JSON and code forms such as `DB_PASSWORD=…`, `"apiKey": "…"` and `let apiKey: String = "…"`.
- **Personal data:**
  - email addresses ending in a real domain
  - payment cards (network prefix, length and Luhn check)
  - phone numbers with a `+` or `00` prefix, a national `0` prefix, the North American format, Indian mobile formats, or a phone label (including `phoneNumber`, 手机, Telefon)
  - Aadhaar numbers (Verhoeff check) and IBANs (mod-97)
  - labelled bank account and EPF UAN numbers

Ordinary code and coding problems are kept: constants such as `1000000007`, constraints, sample input, timestamps, decimals, IDs, Python `q @ k`, decorators, `git@host:` remotes, ssh targets, and prose about Bearer authentication. Lines that only pass a credential around (`self.password = password`) are kept too. Lines starting with `Input:`, `Output:` or `Example` keep phone numbers and email addresses, because those are test data in problems such as "Masking Personal Information".

The frozen image covers the corresponding OCR boxes.

**Known gaps:**
- unreadable text, split tokens and OCR misspellings
- two-line YAML or plist pairs
- non-English labels other than those listed
- US numbers written without separators or a label
- Indian numbers split 5-5 without a label or prefix
- PAN, SSN and passport numbers
- obfuscated emails ("name at domain dot com")
- all-lowercase or all-digit Bearer values: lower-case values shorter than 16 letters (such as a dictionary word), hyphenated lower-case values (`Bearer abcdefghijklmnop-qrstuv`), all-capitals values and numbers shorter than 4 digits stay visible; longer ones are hidden by a rule added on 2026-12-31, not yet shown closed on a held-out split
- PGP private-key blocks, private-key blocks with non-dash headers, and connection-string `Password=…;` values: hidden by rules added on 2026-12-31 and extended the same day after a review, but listed here until a held-out split shows them closed
- a dashless key block whose key lines OCR broke into five or more pieces, or into pieces of fewer than 40 characters in all (a short last line, for example), when no line has an unbroken run of 32
- connection strings written without `;` (libpq's `host=… password=…`)
- a connection-string password with no other key on its line or, for a string split over lines, none within three lines (a blank line ends the search); a split string written with spaces around `=`; and a spaced password with fewer than two other keys on its line (`Server=h;Password = x;`)
- a connection-string password that contains a space (only its first word is hidden), and one shaped like a dotted name (`Password=hunter.two;`), which is kept as a reference
- faces and graphical codes

The rules of 2026-12-31 were scored only on the redaction benchmark's development split (benchmarks/results/2026-12-31-redaction.md), which is regression evidence only. Under the benchmark's protocol, a gap counts as closed only on a held-out split written after the fix.

Further gaps were found on 2026-12-12 by reading and running the code for the redaction benchmark (benchmarks/redaction/PROTOCOL.md, Appendix A). They are not yet measured. Each was confirmed on one example run through the redaction:

- **Slack:** tokens with other `xox` letters, such as refresh tokens (`xoxe-`), and Slack workflow or trigger webhooks (`hooks.slack.com/workflows/…`, `/triggers/…`).
- **Discord:** webhooks with a version in the path (`discord.com/api/v10/webhooks/…`).
- **Telegram:** bot tokens written without the `bot` prefix.
- **JWT and JWE:** unsecured JWTs with an empty signature, and five-part JWE tokens.
- **URL passwords:** a password in a URL that contains an unencoded `@` or `/`, of which only part is hidden.
- **Flags:** short flags with the value attached, such as `-pVALUE` and `-uUSER:PASSWORD`.
- **Signed URLs:** `X-Amz-Signature` and `X-Goog-Signature` parameters.
- **URL fragments:** a token after `#` (`#access_token=…`) when it is the last parameter and only letters and digits.
- **Assignments:**
  - credential assignments on lines that start with `Input:`, `Output:`, `Example` or `Explanation:`;
  - values in Python triple quotes;
  - values that look like a reference or placeholder (`$…`, `@…`, `%…`, `<…>`);
  - unquoted numbers of up to 6 digits;
  - unquoted passphrases of three or more words;
  - and, outside configuration files, unquoted values made only of letters, digits and `_` that are shorter than 16 characters or lack mixed case and a digit.
- **Emails:** addresses whose ending is neither two letters nor one of the generic endings the redaction lists (for example `.careers`).
- **Phones:** North American numbers separated only by spaces, without a label, and `+` numbers separated by dots, other than `+1.NXX.NXX.XXXX`.
- **IDs and payments:**
  - Aadhaar numbers written as 12 digits in a row without a label;
  - UPI IDs with a name before `@`;
  - 19-digit cards grouped 4-4-4-4-3, whose last 3 digits stay visible.

One over-redaction was found the same way: a Swift declaration of a credential-named optional property, such as `var password: String?` (or `String!`), is hidden although it holds no value.

Two more were found by an adversarial probe of the 2026-12-31 rules, and remain after the review fixes of the same day: an English word of 16 or more letters after "bearer" or "bearer:" ("ring bearer responsibilities") is hidden, and so is a value in code that looks like a connection string's password pair. That is code that joins statements with `;` on a line that also names a connection-string key (`user=u;password=pw;`), the same written one statement a line without spaces (`host=h;` then `password=pw;`), or written with spaces on a line with two such keys (`host = h; user = u; password = pw;`).

Recognized text is untrusted, so redaction time matters too. Until 2026-12-31 a long run of dashes or of address characters took time growing with the square of its length (12,000 hyphens about 5 s in an optimized build); such runs now take time in proportion to their length, and a unit test guards it. Two shapes still grow that way: a long line of names joined by `.` or `-` (12,000 characters of `a-a-a-…` take about 4.5 s) and a long line of many credential-named pairs (12,000 characters of `pwd=pwd=…` take about 11 s).

About 3% of rows of four 4-digit numbers form a valid card number and are hidden. Review every image and avoid sharing sensitive documents. The capture module opens no network connections, writes no recordings, and cannot execute instructions from recognized text. Stopping or changing the selection discards the frozen image.

**Which screen text a request attaches (OCR-NOT-FROZEN).** The Live page's screen text changes whenever a newer reading arrives, so a request attaches a copy, never what the region reads when the request is built:

- A typed question or a follow-up attaches the copy of the redacted text that the Live page took when it last drew before the user clicked. The page passes that copy with the request, so a reading that arrives in between is not sent. The copy records when it was taken.
- A spoken question attaches the screen text frozen when its review was opened, with the transcript. The review card shows that text under "Also sent", says when the Live page showed it (the review's freeze time), and says that newer screen text is not sent. "Review again…" freezes the current text. A review opened before any screen text was shown sends none, and the card says so.
- Either copy is attached only with the session's consent, while screen analysis runs, because the page shows the text and its "Attach this OCR text" switch only then, and while that switch is on when the user asks. While sharing is paused or stopped, or the switch is off, a review's copy is not sent.
- The answer card names the screen text it used and when it was copied: "as the Live page showed it at" the time the page took the copy, which can be before the click, or "frozen with the spoken-question review at" the review's time. The time is when the page copied the text, not when Vision read it: the app does not record a reading's own time.

Mocked tests cover this (`FrozenScreenTextTests`, `ScreenTextSnapshotTests`). No test clicks the buttons, and none of it has been checked on screen.

## Interactive validation on a development build

1. Start a mock session and enable the microphone. In a quiet room say “How does binary search work?” Watch the level meter, check partial revisions and verify that the transcript stabilizes after a pause.
2. Select Hindi and speak a question after the local Hindi speech assets are installed. Repeat with automatic mode and record issues for each locale.
3. Open a synthetic document containing a table, a compiler error, and a fake credential. Share that single window and review the redacted OCR. Freeze the selected region, preview the mask, then discard it.
4. Change the region while recognition is running. Verify the previous preview disappears. Stop sharing through macOS and verify the indicator and frozen image clear.
5. Play a synthetic spoken question from the selected application with system audio enabled. Compare the labeled transcript with a simultaneous microphone utterance.
6. Deny permissions, switch audio interfaces and close the session window. Verify a recoverable status message and that recording stops.
7. With the microphone and a shared window running, click "Pause mic" and "Pause sharing". Verify each shows "Paused", the macOS microphone and screen-recording indicators go off, the transcript stays, and speech while paused adds nothing. Click "Resume mic" and "Resume sharing": the same window is read again without the picker, and new speech is transcribed. Pause again, turn off the consent switch, and verify both sources stop.
8. Under Privacy → Screen analysis, choose "Every 2 seconds" while sharing a window with a running clock or a scrolling log. Verify the screen text changes about every 2 seconds, then return to "Twice a second (default)". Relaunch and verify the choice was kept.
9. At "Twice a second (default)", share a code editor with a blinking caret and nothing else moving. After the first few seconds, verify the OCR time on the Library page changes no more often than about every 4 seconds. Type one character: the screen text shows it within about 4 seconds. Paste several lines: the screen text shows them within about a second.
10. Share a window with a running clock, tick "Attach this OCR text", say or play the question "What time does the clock show?" and click "Review spoken question…". Wait until the screen text shows a later time, then click "Answer spoken question". Verify the card showed the earlier time under "Also sent", under a line that starts "The screen text the Live page showed at" the review's time, and that the answer card says "Attached the screen text frozen with the spoken-question review at" the same time. The answer should give the earlier time, though a model can misread it. Then type a question and click "Generate answer": the answer card says "Attached the screen text as the Live page showed it at" a time no later than your click. docs/ON_SCREEN_CHECKS.md, Part 13, has the same checks step by step.

The automated capture suite uses generated images and synthetic audio levels. It never opens a user microphone or selects a real screen to satisfy a test.
