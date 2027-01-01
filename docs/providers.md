# Настройка моделей / Model setup

Для встроенных команд модель и ключ не нужны. Для планирования выбери провайдера в настройках моделей. Если нужен ключ, сохрани его в связке ключей. Проверь подключение, выбери точный идентификатор модели и начни с текстового запроса без снимка. После выбора Live или Realtime проверь подключение ещё раз для проверки WebSocket.

При выборе облачного сервиса на сервер могут уйти текст запроса, настройки инструкций, содержимое интерфейса из Accessibility и, при включённых снимках, изображение экрана. Не передавай секреты. API может оплачиваться отдельно от ChatGPT Plus или Google AI Pro. Проверка подключения запрашивает список моделей. Она не гарантирует, что конкретная модель примет изображение или сможет выполнить задание.

Для работы без интернета выбери встроенные команды или доверенный локальный сервер с уже установленной моделью. В Ollama отключи облачные функции, в LM Studio загрузи мультимодальную сборку вместе с подходящим проектором. Кито не устанавливает модели автоматически.

## Подписка ChatGPT · Kito 3.0.0

1. Закрой старую версию через меню ската. Открой Kito 3.0.0 и нажми на ската → «Модели» → «Обработка» → «Подписка ChatGPT».
2. Если уже выполнен вход через ChatGPT в Codex, появится «Вход через ChatGPT подтверждён». Иначе нажми «Войти через ChatGPT» и закончи вход в браузере. Проверка входа определяет способ авторизации, без проверки остатка лимитов. Если Codex использует ключ API, смени способ входа в самом Codex. Kito не заменяет чужие сеансы автоматически.
3. Закрой настройки и спроси «Сколько будет 147 плюс 23?». Для обычного вопроса доступ к экрану не нужен. Для отключения выбери встроенные команды. Сеанс Codex останется активным.

В режиме «Авто» Kito выбирает Luna для вопросов и Terra для команд управления и задач с контекстом окна. Можно выбрать модель вручную или оставить выбор за Codex. Запросы расходуют лимиты Codex твоего аккаунта. Подписка не пополняет баланс API. OpenAI Responses и Realtime остались отдельными вариантами с ключом. Звук по-прежнему обрабатывается на Mac. Кито не получает пароль и не читает файлы авторизации. Для этого режима нужен актуальный ChatGPT для Mac со встроенным Codex или установленный Codex CLI.

Разрешённые снимки передаются Codex через временный JPEG в приватной папке. После завершения запроса или отмены Kito удаляет папку. При аварийном завершении файл может остаться. Не включай передачу окна для работы с секретами.

## ChatGPT subscription

Quit any previous Kito instance. Choose Models → Processing → ChatGPT subscription. Kito checks the Codex login method. If signed out, choose Sign in with ChatGPT and complete the browser flow. If Codex is using an API key, switch authentication in Codex first. Return to built-in commands to disconnect Kito without signing out other clients.

Install ChatGPT for Mac with its included Codex CLI or a recent standalone Codex CLI. Auto selects Luna for questions and Terra for controls or window context. You can also select a model manually or use the Codex default. Requests count toward your Codex limits. There is no automatic API fallback. Check sign-in only verifies the authentication method. Try a plain text question to verify inference. [Authentication](https://developers.openai.com/codex/auth/) · [Non-interactive mode](https://developers.openai.com/codex/noninteractive/)

## Getting started

Choose a provider in Models, save a developer key if required and test the connection. Select the exact identifier advertised by the server. Repeat the test with a selected Live or Realtime model to check the WebSocket handshake. Test a simple text turn before enabling screenshots. A successful list request verifies connectivity and authorization to enumerate models. It does not verify inference. A ChatGPT Plus or Google AI Pro subscription does not establish API access. Check charges and provider retention policies before connecting.

| Provider | What to configure | Requests |
| --- | --- | --- |
| Built-in commands | No model, runtime or key | No model traffic |
| Ollama | Start the local app, install a local model separately. Default http://127.0.0.1:11434 | /api/tags, /api/show, /api/chat |
| LM Studio | Load a model and start the local server. Default http://127.0.0.1:1234 | /v1/models, /api/v1/models for metadata, /v1/chat/completions |
| OpenAI-compatible / MLX | Enter the full API prefix including /v1 if required. Use a trusted loopback server for local inference. | /models, /chat/completions |
| Gemini | Google AI Studio API key and a generateContent model | models.list and generateContent |
| Gemini Live | Same key. Select a bidiGenerateContent model supporting audio output and function calling. | Live v1beta WebSocket |
| OpenAI Responses | OpenAI developer API key and a Responses-compatible model | /v1/models and /v1/responses with store disabled |
| OpenAI Realtime | Same key. Select a Realtime model with text output. | /v1/models and /v1/realtime WebSocket |

For Qwen2.5-VL-7B-Instruct Q4_K_M use a runtime that supports the exact model architecture and quantization. For split GGUF vision packages load the matching mmproj in the runtime. A text-only server cannot gain image support by renaming a model. MLX runs through an existing compatible server. Kito does not load weights directly or convert model formats. The metadata reader detects declared vision, tool support, maximum context and format where the server exposes them. Unknown values stay unknown. It cannot inspect a server's projector files. Confirm image support using a harmless test window before sharing a real screen.

## Privacy and limitations

The selected planner receives the task, custom instructions and any Accessibility observations included by the engine. A JPEG can accompany a turn when enabled. Speech recognition, synthesis and action execution are separate from the model transport. Live adapters send finalized text and optional JPEG, with an isolated socket for each turn. OpenAI Realtime returns text. Gemini Live must submit one structured proposal, and audio-only replies are discarded. These are planning adapters, without full-duplex microphone or speaker streaming over a provider connection. No credentials are required to launch the app.

The built-in command path skips the model client. Ollama and LM Studio accept only loopback origins. Kito rejects known cloud model tags and remote metadata in Ollama. For offline use [disable Ollama cloud features](https://docs.ollama.com/faq) and verify that your runtime does not relay data. Kito cannot enforce network policy on another process. The compatible provider also accepts remote HTTPS endpoints. Use only trusted servers. Never enter a secret in a URL, model name or custom instruction. Keep keys in the dedicated Keychain field. Google APIs share one key and OpenAI APIs share another. Custom keys are scoped to the base URL. Gemini Live uses Google's WebSocket key query parameter in memory during the TLS handshake. Do not record network traces with credentials. Kito uses an ephemeral URL session, rejects HTTP redirects and avoids displaying server error payloads.

For 401/403 check key permissions. For 404 verify the exact model and API prefix. For 429 check rate limits or billing. If vision fails, verify the projector, model capabilities and server context limit, then retry without images. If the selected socket fails, verify model compatibility and WebSocket connectivity. Switching to REST is a manual choice. There is no automatic cloud fallback.

## Verification

Run the isolated test executable from the repository root on macOS with Xcode tools.

    swiftc -D PROVIDER_TESTS Intelligence/*.swift Tests/ProviderTests.swift -o /tmp/kito-provider-tests
    /tmp/kito-provider-tests

The macOS arm64 test run passed offline HTTP fixtures for all five REST adapters, endpoint restrictions, metadata, unsupported models and incomplete response rejection. The test-only compiler flag intercepts requests with URLProtocol and supplies a dummy token. The shipping configuration omits both hooks. Live network inference, WebSocket handshakes, real Keychain writes and local runtime performance remain unverified. The development sandbox denied loopback listener creation. No paid API credentials were used.

## API references

- [Gemini Models](https://ai.google.dev/api/models), [GenerateContent](https://ai.google.dev/api/generate-content), [Live](https://ai.google.dev/api/live), [Google SDK WebSocket handshake](https://github.com/googleapis/js-genai/blob/main/src/live.ts)
- [OpenAI image input](https://developers.openai.com/api/docs/guides/images-vision), [model list](https://developers.openai.com/api/reference/resources/models/methods/list), [Realtime WebSockets](https://developers.openai.com/api/docs/guides/realtime-websocket), [Realtime conversations](https://developers.openai.com/api/docs/guides/realtime-conversations)
- [Ollama tags](https://docs.ollama.com/api/tags), [show](https://github.com/ollama/ollama/blob/main/docs/api.md), [chat](https://docs.ollama.com/api/chat), [vision](https://docs.ollama.com/capabilities/vision)
- [LM Studio model metadata](https://lmstudio.ai/docs/developer/rest/list), [Chat Completions](https://lmstudio.ai/docs/developer/openai-compat/chat-completions)
