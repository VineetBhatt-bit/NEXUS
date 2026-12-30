# Inference and interview reasoning

The desktop client calls `InferenceEngine.answer` with one candidate question, an interview mode, and the evidence the user selected. The handler receives the chosen route followed by ordered text fragments. An error after text arrives leaves a partial answer. Only a provider completion marker completes a generation. Answers, suggested tests and model feedback remain generated material until a separate verifier records evidence.

## Local models

Run Ollama on its default loopback address and refresh the model list. NEXUS reads the installed models from `/api/tags`. Local mode filters remote model and remote host markers, cloud tags, entries without a model format, and explicitly non-completion models. The client never downloads models. The Ollama service is part of the local trust boundary. Run an owner-controlled service that accurately reports its models.

With automatic selection, short questions use the smallest eligible installed model by size. The classifier uses interview mode and question wording to identify coding and reasoning tasks. For a spoken question it reads the question the user reviewed, not the app's request text. Coding tasks prefer an installed Qwen3-Coder 30B, then an available coding model. Deeper tasks prefer the largest eligible model. On a machine with one eligible model, each route uses that model. A manually selected model must appear in the current inventory. Size is a heuristic for resource use and capability. Model recognition and local execution are distinct checks.

Automatic selection is also memory-aware. A model fits when the size `/api/tags` lists for it, the size of its quantised weights, is at most this Mac's physical memory less a reserve. The reserve is 25 %, a provisional rule of thumb the owner has not chosen. While any eligible model fits, only models that fit are considered, so a deeper task takes the largest model that fits and a coding task takes Qwen3-Coder 30B only if it fits. When none fits, the smallest eligible model is used. A manually selected model is used whether or not it fits. The Dashboard warns when the model the next request would use does not fit, and the Models page marks such models and shows each model's parameter size and quantisation. The reserve does not account for the context window's cache. On the development Mac (24 GB), `qwen3-coder:30b` (18,556,700,761 bytes) fits with about 0.77 GB to spare, yet loading it is known to cause heavy swapping, so the reserve may be too small.

"Check model" on the Models page checks the preferred model, or with automatic selection the model the Dashboard names. It runs only when pressed. It reads the inventory, asks `/api/show` for the parameter count, quantisation and trained context length, and sends a one-token `/api/generate` request with the app's own fixed prompt and the context window requests use. The result is loadable, installed but not answering (with Ollama's reason, such as insufficient memory), not installed, or not responding. The check loads the model, which then stays resident like any other request's model. Ending the session and "Delete everything" clear the shown result, and a check still running then reports nothing.

A reviewed JPEG attachment requires a model reporting the vision capability. An attached image can contain personal information outside the scope of text redaction. OCR text can be used independently. The warm-up operation loads an installed model using an empty prompt. After inference, the Ollama request asks the service to keep the model resident for five minutes. The service controls actual residency.

## Cloud and hybrid processing

Enter the full HTTPS Chat Completions endpoint and model identifier for an OpenAI-compatible provider. Set an API key if the service requires it. The engine holds that value in memory for the request. URL credentials, query parameters, redirects and plaintext cloud HTTP endpoints are rejected. Tokens from the provider are consumed using the Chat Completions SSE protocol. Compatibility depends on the model, endpoint and account. No cloud account was used in local development testing.

Cloud processing needs explicit consent. The question is included in each cloud request. History, resume, OCR text, transcript and reviewed images each require their corresponding context permission. Text pasted into the question itself will be sent as part of the question. Context sharing and provider choice should be reviewed before enabling the cloud. A hybrid request starts locally. Only an availability failure before the first token, or a request too large for the local context window, can move that request to the consented cloud destination. Every cloud request, plain or fallback, stops when an attached source lacks cloud permission, and the message names that source's sharing switch. Missing local vision capability also stops the request. Earlier turns derived from an unshared source are left out of cloud requests. A cloud route label, plain or fallback, then ends with how many of the newest four earlier turns were left out, for example `api.example.com · model · 2 earlier turns withheld` (DATA-8). An answer records the sources of what its route sent, its attachments and the earlier turns it carried, so later cloud requests withhold it only for those (DATA-9). A spoken-question request always requires transcript permission to use a cloud endpoint. The engine never races a paid request against a local request.

**Cloud prompt budget.** Every cloud request, plain or fallback, is fitted to a prompt budget by the same `TokenEstimate` rules as a local request is fitted to its window. The budget is set under API configuration and remembered by Save provider. Its default is 8,192 estimated tokens, a provisional choice meant to leave room for an answer even on a model with an 8,192-token window; the page offers 8,192 to 131,072. The chat template reserves 128 tokens of it and a shared reviewed image 1,024 more. Attachments are shortened first, and the route label says "transcript shortened" when the transcript had to go below the reviewed excerpt. A request whose question alone does not fit is refused before anything is sent, with the estimate and the room. The estimate was measured only against `qwen3-coder:30b`; cloud providers use their own tokenizers, so a provider may still refuse a prompt that fits. The budget limits the prompt, not the answer, whose length the provider controls.

**Cloud retries.** A cloud request that fails before its first answer token with a lost connection, HTTP 429, 502, 503 or 504 is sent again, up to three attempts in all. The waits double from one second (1 s, then 2 s). A Retry-After header, in seconds or as an HTTP date, is honoured up to 10 seconds: the request waits the longer of it and the backoff, and a provider that asks for longer is not retried. No other HTTP status is retried, and nothing is retried after answer text has arrived. A lost connection is retried only when it happens before the provider's response arrives: once the provider has answered with a success status, a failure before the first answer token is not retried, because the provider has accepted the request. Before each retry the engine checks that the request was not cancelled. Cancellation is how the app withdraws a running answer when cloud permission narrows, and it is what stops a retry after consent is withdrawn. The engine also repeats its consent and sharing check, but on the settings the request started with, so that repeat cannot see a later change by itself. These values are provisional. A provider may still bill a request that then failed, for example one it received before the connection was lost but before it answered, or one it refused with 502, 503 or 504 after starting it, so a retried request can be billed twice. The retries are tested only against a scripted stand-in for a provider.

## Boundaries and operational details

- HTTP sessions are ephemeral. Requests use bounded input and output and a 45-second inactivity timeout. A whole request may take up to 150 seconds for a cloud provider and 900 seconds for Ollama, enough for an 8,192-token local answer at about 10 tokens per second plus a cold load. An inventory read has a six-second request timeout. The engine retries a local interrupted request once if the failure occurs before output, and a cloud request as described under "Cloud retries".
- The caller awaits every token callback. There is no unbounded queue of pending UI events. The UI can cancel its task to abort an in-flight request. An oversized record, malformed stream or provider-reported error ends generation.
- The prompt includes recent turns, plus clipped selected reference material. It places untrusted evidence in a JSON user message. A spoken question is sent only after the user reviews it. The question they reviewed goes in its own untrusted `spokenQuestion` field, the lines they ticked go in the transcript field, and the request field keeps the app's own text. A long transcript keeps its newest speech: it is clipped to 8,000 bytes from the oldest end. A small local window shortens it further from the oldest end, after the other references, and the route label then says "transcript shortened". Text filtering targets common credential formats and email addresses. It is a best-effort filter and cannot identify every kind of sensitive information. Model text has no tool permissions. Generated code must pass through the separate verification workspace.
- Eight completed results can be reused in memory. Cache identity includes the endpoint, credential fingerprint and serialized disclosed context. A short list of context-free definition questions recognizes equivalent phrasings. Code, personal questions and other inputs require the same request contents. Clearing the cache invalidates in-flight insertions. Disable the cache for independent sampling.
- The heuristic classifier and prompt instructions do not validate factual correctness, candidate qualifications, language complexity, code safety or asymptotic bounds. The engine routes defensive cybersecurity interview questions and provides no offensive tooling.
- Third-party models, GPU memory, loaded model state, network latency and actual token counts affect timing and output quality. No model weights are bundled. Hosted inference may incur charges according to the configured provider.

The streaming transports implement the published [Ollama chat](https://docs.ollama.com/api/chat), [Ollama inventory](https://docs.ollama.com/api/tags) and [Chat Completions](https://developers.openai.com/api/reference/resources/chat) APIs. The two chat transports are each a `ChatProvider` (`Sources/NexusIntelligence/ChatProvider.swift`): a provider only writes the request and reads a refusal. The engine checks consent, sharing, the endpoint and the token budget before it makes a provider, and keeps the session choice, the refusal of redirects, the answer cache, the retries and the stream limits.


## Local context budgets

The client sets `num_ctx` (the context window) and `num_predict` (the most tokens an answer may use) on every local request. The defaults are a 16,384-token window and answers of up to 4,096 tokens, the owner's choice on 2026-11-30. The Models page offers windows of 4,096 to 32,768 tokens and answers of 1,024 to 8,192 tokens, and remembers the choice. An answer uses at most half the window. A model's own limit from its Ollama inventory entry can lower the window. Local requests reserve 128 tokens for the chat template, and 1,024 more for a reviewed image. Changing the window makes Ollama reload the model.

**Ollama must refuse, not truncate.** Every local chat request sets `"truncate": false` and `"shift": false`. Observed with Ollama 0.34.2 on 2026-11-30:

- **Without `truncate: false`**, a 2,028-token prompt in a 1,024-token window was cut to 514 tokens. The log read `truncating input prompt limit=514 prompt=2028 keep=4 new=514`, and the reply was HTTP 200. The cut removes the start of the prompt, which is the system instructions that mark evidence as untrusted.
- **With it**, Ollama answered HTTP 400 with `exceed_context_size_error` and the exact counts. The engine reports this as "This request is N tokens, more than the M-token local context window." This held for streaming and non-streaming requests. Placed inside `options`, the flag had no effect.
- **Without `shift: false`**, an answer that reached the end of the window continued after Ollama discarded the start of the context (`slot context shift, n_keep = 4, n_discard = 509`). With it, the answer stops. A local answer that stops at its length limit or at the window's end says so and points to the Models settings. Any text already shown stays as a partial answer.
- Older Ollama versions may ignore these fields. They were verified only with 0.34.2.

**Estimating the prompt size.** Ollama 0.34.2 has no endpoint for counting tokens. To fit attachments and to reject a clearly oversized question before contacting Ollama, the engine uses `TokenEstimate`:

- digits, symbols, newlines, and spaces that do not join a word cost one token each
- non-ASCII characters cost their UTF-8 length
- word-like runs of ASCII letters cost one token per three letters
- camelCase identifiers are counted word by word when every word has at least three letters
- other letter runs cost one per letter

Measured against `qwen3-coder:30b` (Q4_K_M) on 2026-11-30, comparing the estimate with Ollama's `prompt_eval_count`:

| Text (full prompts as the app builds them) | Bytes | Tokens | Estimate |
| --- | ---: | ---: | ---: |
| English problem statement | 3,043 | 596 | 1,146 |
| Python code | 3,364 | 783 | 1,457 |
| A list of numbers | 2,856 | 2,028 | 2,273 |
| Hindi | 3,546 | 1,133 | 3,067 |
| Chinese | 2,617 | 514 | 2,138 |
| Live request with OCR, transcript, profile and history | 5,107 | 2,506 | 3,175 |

Codex's earlier rule counted one token per byte. That is five times the real count for English, and it rejected a 2,000-byte question in the 4,096-token window (INFE-1). The estimate was at or above the real count for every natural-text sample measured: English, snake_case and camelCase code, numbers, Hindi, Chinese, Cyrillic, Arabic, emoji, URLs, base64, markdown and symbol-heavy code. It was about half the one-token-per-byte count for English and snake_case code. camelCase code (2,889 bytes, 482 tokens) was estimated at 1,459, about half the byte count. Constant names in SCREAMING_SNAKE_CASE and non-Latin scripts were counted closer to their byte count. Hex hashes and long digit strings were under by at most 2%, which the 128-token reserve covers.

Random lowercase "words" were the one real under-count, at about 65% of the real count. If such text is longer than the whole window, Ollama refuses it with exact counts. If it is shorter, it leaves less room for the answer, which then stops early and says so. Either way, nothing is silently truncated. In hybrid mode, a request that does not fit locally, by the estimate or by Ollama's refusal, may move to the cloud. The same consent and per-source sharing checks apply. If a missing sharing permission stops it, the message says the request was too large for the local window. An answer that has already started streaming locally never moves to the cloud. If the window leaves no room for input at all, for example a small-context model with an image, the request fails with a message instead.

Each attachment has an allowance, and the engine shortens attachments at Unicode scalar boundaries and marks what it omits. The candidate's question is never shortened: a question that cannot fit fails with the sizes. Image-token costs and custom chat templates vary by model, and the engine has no model-specific tokenizer.

**Memory.** For `qwen3-coder:30b`, Ollama stored the context at 8 bits per value: 816 MiB for 16,384 tokens, about 51 MiB per 1,024 tokens. With a 16,384-token window, Ollama reported `49 layers ( 5 overflowing)` on this 24 GB Mac: 5 layers ran on the CPU. Generation measured about 51 tokens per second, against about 55.6 at 8,192 tokens. These are two runs each, while the Colima VM was running: observations, not a benchmark.

## Measured local streaming

On 2026-11-30, the Apple M4 Pro Mac with 24 GB of unified memory ran `./scripts/benchmark-inference.sh 20` against the installed `qwen3-coder:30b` Q4_K_M model. The probe used the production engine, a release-optimized client, loopback HTTP and the application cache disabled. It varied a synthetic integer addition question across twenty requests. Ollama reported no resident model before the run and a 4,096-token context afterward. That was the default window then; the default is now 16,384 tokens, and these figures have not been re-measured with it. Its reported resident model size was 18,938,698,134 bytes, including 17,898,416,372 bytes of VRAM.

| Elapsed time across all 20 requests | p50 | p95 | p99 |
| --- | ---: | ---: | ---: |
| First non-whitespace answer fragment | 273.3 ms | 2,138.9 ms | 20,688.5 ms |
| Complete answer | 338.2 ms | 2,157.4 ms | 20,718.3 ms |

The first trial included loading the model and took 20.69 seconds to first text. All 20 requests streamed successfully and returned exactly the expected integer. The client used 0.311 CPU seconds and 12.7 MiB peak resident memory, excluding the separate model server. Percentiles use nearest rank. At this sample size, p99 is the slowest trial. The observed first-text p95 and p99 missed the 1,500 ms simple-response upper target. These short synthetic questions measure transport, model loading and generation on this machine. They do not establish general interview accuracy, long-form coding performance or independent tail-latency estimates.

Run the synthetic benchmark with a locally installed chat model and the Ollama service listening on loopback. No cloud credentials are needed. The separate integration test streams a binary-search explanation and checks its route, fragments and logarithmic-complexity terminology.

```sh
./scripts/benchmark-inference.sh 20
NEXUS_LIVE_OLLAMA=1 ./scripts/swift.sh test --filter LiveOllamaTests
```

The benchmark is compiled with the engine's sources outside the Swift package, so `swift build` does not build it. `./scripts/benchmark-inference.sh --check` only compiles it, without Ollama.
