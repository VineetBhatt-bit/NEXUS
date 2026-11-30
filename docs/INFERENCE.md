# Inference and interview reasoning

The desktop client calls `InferenceEngine.answer` with one candidate question, an interview mode, and the evidence the user selected. The handler receives the chosen route followed by ordered text fragments. An error after text arrives leaves a partial answer. Only a provider completion marker completes a generation. Answers, suggested tests and model feedback remain generated material until a separate verifier records evidence.

## Local models

Run Ollama on its default loopback address and refresh the model list. NEXUS reads the installed models from `/api/tags`. Local mode filters remote model and remote host markers, cloud tags, entries without a model format, and explicitly non-completion models. The client never downloads models. The Ollama service is part of the local trust boundary. Run an owner-controlled service that accurately reports its models.

With automatic selection, short questions use the smallest eligible installed model by size. The classifier uses interview mode and question wording to identify coding and reasoning tasks. Coding tasks prefer an installed Qwen3-Coder 30B, then an available coding model. Deeper tasks prefer the largest eligible model. On a machine with one eligible model, each route uses that model. A manually selected model must appear in the current inventory. Size is a heuristic for resource use and capability. Model recognition and local execution are distinct checks.

A reviewed JPEG attachment requires a model reporting the vision capability. An attached image can contain personal information outside the scope of text redaction. OCR text can be used independently. The warm-up operation loads an installed model using an empty prompt. After inference, the Ollama request asks the service to keep the model resident for five minutes. The service controls actual residency.

## Cloud and hybrid processing

Enter the full HTTPS Chat Completions endpoint and model identifier for an OpenAI-compatible provider. Set an API key if the service requires it. The engine holds that value in memory for the request. URL credentials, query parameters, redirects and plaintext cloud HTTP endpoints are rejected. Tokens from the provider are consumed using the Chat Completions SSE protocol. Compatibility depends on the model, endpoint and account. No cloud account was used in local development testing.

Cloud processing needs explicit consent. The question is included in each cloud request. History, resume, OCR text, transcript and reviewed images each require their corresponding context permission. Text pasted into the question itself will be sent as part of the question. Context sharing and provider choice should be reviewed before enabling the cloud. A hybrid request starts locally. Only an availability failure before the first token can move that request to the consented cloud destination. The fallback stops when an explicitly attached source lacks cloud permission. Missing local vision capability also stops the request. If history is withheld during fallback, the route label identifies that omission. A spoken-question request always requires transcript permission to use a cloud endpoint. The engine never races a paid request against a local request.

## Boundaries and operational details

- HTTP sessions are ephemeral. Requests use bounded input and output, a 45-second inactivity timeout and a 150-second HTTP resource timeout. An inventory read has a six-second request timeout. The engine retries a local interrupted request once if the failure occurs before output.
- The caller awaits every token callback. There is no unbounded queue of pending UI events. The UI can cancel its task to abort an in-flight request. An oversized record, malformed stream or provider-reported error ends generation.
- The prompt includes recent turns, plus clipped selected reference material. It places untrusted evidence in a JSON user message. The spoken-question action uses the transcript as a separate evidence field and supplies the user request separately. Text filtering targets common credential formats and email addresses. It is a best-effort filter and cannot identify every kind of sensitive information. Model text has no tool permissions. Generated code must pass through the separate verification workspace.
- Eight completed results can be reused in memory. Cache identity includes the endpoint, credential fingerprint and serialized disclosed context. A short list of context-free definition questions recognizes equivalent phrasings. Code, personal questions and other inputs require the same request contents. Clearing the cache invalidates in-flight insertions. Disable the cache for independent sampling.
- The heuristic classifier and prompt instructions do not validate factual correctness, candidate qualifications, language complexity, code safety or asymptotic bounds. The engine routes defensive cybersecurity interview questions and provides no offensive tooling.
- Third-party models, GPU memory, loaded model state, network latency and actual token counts affect timing and output quality. No model weights are bundled. Hosted inference may incur charges according to the configured provider.

The streaming transports implement the published [Ollama chat](https://docs.ollama.com/api/chat), [Ollama inventory](https://docs.ollama.com/api/tags) and [Chat Completions](https://developers.openai.com/api/reference/resources/chat) APIs.


## Local context budgets

The client explicitly requests `num_ctx` and `num_predict`. The defaults are 4,096 context tokens and up to 1,024 output tokens. The model’s context limit from its Ollama inventory entry can lower the requested context window. Older inventories can omit that limit. Local requests reserve 128 tokens for the chat template and 1,024 more for a reviewed image. Image-token costs and custom model templates vary. The budget exposes a configurable context range of 1,024–32,768 tokens to callers. Raising it can increase memory pressure.

To preserve typed input, the engine checks the UTF-8 length of the serialized message contents against the remaining token budget. This is a conservative estimate for text models with byte-fallback tokenization. It rejects an oversized question before generation. Transcript, OCR, profile and recent history each get an evidence allowance. The engine trims those references at Unicode scalar boundaries and marks omissions. If the remaining budget cannot hold the source fields alongside the question, the request fails with a message. The engine has no provider-specific tokenizer or visual patch counter.

## Measured local streaming

On 2026-11-30, the Apple M4 Pro Mac with 24 GB of unified memory ran `./scripts/benchmark-inference.sh 20` against the installed `qwen3-coder:30b` Q4_K_M model. The probe used the production engine, a release-optimized client, loopback HTTP and the application cache disabled. It varied a synthetic integer addition question across twenty requests. Ollama reported no resident model before the run and a 4,096-token context afterward. Its reported resident model size was 18,938,698,134 bytes, including 17,898,416,372 bytes of VRAM.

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
