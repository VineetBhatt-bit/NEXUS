# Inference and interview reasoning

The desktop client calls `InferenceEngine.answer` with one candidate question, an interview mode, and the evidence the user selected. The handler receives the chosen route followed by ordered text fragments. An error after text arrives leaves a partial answer. Only a provider completion marker completes a generation. Answers, suggested tests and model feedback remain generated material until a separate verifier records evidence.

## Local models

Run Ollama on its default loopback address and refresh the model list. NEXUS reads the installed models from `/api/tags`. Local mode filters remote model and remote host markers, cloud tags, entries without a model format, and explicitly non-completion models. The client never downloads models. The Ollama service is part of the local trust boundary. Run an owner-controlled service that accurately reports its models.

With automatic selection, short questions use the smallest eligible installed model by size. The classifier uses interview mode and question wording to identify coding and reasoning tasks. Coding tasks prefer an installed Qwen3-Coder 30B, then an available coding model. Deeper tasks prefer the largest eligible model. On a machine with one eligible model, each route uses that model. A manually selected model must appear in the current inventory. Size is a heuristic for resource use and capability. Model recognition and local execution are distinct checks.

A reviewed JPEG attachment requires a model reporting the vision capability. An attached image can contain personal information outside the scope of text redaction. OCR text can be used independently. The warm-up operation loads an installed model using an empty prompt. After inference, the Ollama request asks the service to keep the model resident for five minutes. The service controls actual residency.

## Cloud and hybrid processing

Enter the full HTTPS Chat Completions endpoint and model identifier for an OpenAI-compatible provider. Set an API key if the service requires it. The engine holds that value in memory for the request. URL credentials, query parameters, redirects and plaintext cloud HTTP endpoints are rejected. Tokens from the provider are consumed using the Chat Completions SSE protocol. Compatibility depends on the model, endpoint and account. No cloud account was used in local development testing.

Cloud processing needs explicit consent. The question is included in each cloud request. History, resume, OCR text and reviewed images each require their corresponding context permission. Text pasted into the question itself will be sent as part of the question. Context sharing and provider choice should be reviewed before enabling the cloud. A hybrid request starts locally. Only an availability failure before the first token can move that request to the consented cloud destination. It uses that destination’s independently filtered context. The engine never races a paid request against a local request.

## Boundaries and operational details

- HTTP sessions are ephemeral. Requests use bounded input and output, a 45-second inactivity timeout and a 150-second HTTP resource timeout. An inventory read has a six-second request timeout. The engine retries a local interrupted request once if the failure occurs before output.
- The caller awaits every token callback. There is no unbounded queue of pending UI events. The UI can cancel its task to abort an in-flight request. An oversized record, malformed stream or provider-reported error ends generation.
- The prompt includes recent turns, plus clipped selected reference material. It places untrusted evidence in a JSON user message. Text filtering targets common credential formats and email addresses. It is a best-effort filter and cannot identify every kind of sensitive information. Model text has no tool permissions. Generated code must pass through the separate verification workspace.
- Eight completed results can be reused in memory. Cache identity includes the endpoint, credential fingerprint and serialized disclosed context. A short list of context-free definition questions recognizes equivalent phrasings. Code, personal questions and other inputs require the same request contents. Clearing the cache invalidates in-flight insertions. Disable the cache for independent sampling.
- The heuristic classifier and prompt instructions do not validate factual correctness, candidate qualifications, language complexity, code safety or asymptotic bounds. The engine routes defensive cybersecurity interview questions and provides no offensive tooling.
- Third-party models, GPU memory, loaded model state, network latency and actual token counts affect timing and output quality. No model weights are bundled. Hosted inference may incur charges according to the configured provider.

The streaming transports implement the published [Ollama chat](https://docs.ollama.com/api/chat), [Ollama inventory](https://docs.ollama.com/api/tags) and [Chat Completions](https://developers.openai.com/api/reference/resources/chat) APIs.
