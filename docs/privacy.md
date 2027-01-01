## Kito 3.0.0

В настройках открой «Голос» и включи «Слушать в фоне по имени „Кито“». Закрой настройки и один раз нажми микрофон. Произнеси имя и команду одной фразой. Когда панель скрыта, микрофон остаётся включённым. Чтобы завершить сеанс, выбери «Остановить всё» в строке меню.

Mac распознаёт речь локально. Пока Kito ждёт обращения, запросы в Codex не уходят. Если распознавание сработает по ошибке, модель может получить текст команды и разрешённый контекст окна.

In Settings → Voice, turn on **Listen for “Kito” in the background**. Close settings and click the microphone once. Say the name and request in one phrase. Hiding the panel leaves the microphone on. Choose Stop everything in the menu bar to end the session.

Speech recognition runs on your Mac. Waiting for the name uses no Codex requests. A recognized command can send text and any approved window context to the selected model. Speech recognition can mishear a name.

# Privacy and control

По умолчанию включены встроенные команды. Для отправки контекста окна модели нужно включить соответствующую настройку и подтвердить запрос. При смене окна потребуется новое подтверждение. Содержимое одного окна может измениться за время задачи. После разрешения модель может получать следующие состояния того же окна. Закрой личные документы перед тестом.

Built-in recognition uses Apple on-device speech when available. No raw audio, screenshot history or telemetry is saved by the app. Preferences, server addresses, model IDs and custom instructions persist in UserDefaults. Do not put secrets there. Provider keys are stored in Keychain. Use Remove key for a selected endpoint. Clearing the current session does not delete preferences, Keychain items or provider records.

A planner receives the request and instructions. Window sharing can include the focused window image, AX labels, other window titles, menus and requested selected text. Screen content is untrusted. Kito blocks secure input and several sensitive apps, but cannot detect all private material in pixels or ordinary text. Never share passwords or codes. A loopback server can itself forward data, so verify its configuration.

Model-suggested changes require individual approval. Verify the target, text and action. A physical interruption can only cancel future operations and depends on event delivery. A submitted request cannot be recalled. Kito has no general shell tool. Exclusions use comma-separated bundle IDs.

## ChatGPT subscription mode

Kito checks the official CLI's login status. It does not copy account tokens or call ChatGPT web endpoints. Login opens the Codex browser flow and its credentials are managed by Codex. Each planning turn starts a separate ephemeral Codex process with a clean environment, user config ignored, ChatGPT login required, read-only sandbox, shell tools, apps, plugins, hooks, subagents and web search disabled. Prompts go through stdin. If window sharing is enabled and approved, an image may be written to a temporary JPEG in a private directory for the CLI and deleted when the request exits, including on cancellation. A crash could leave this file behind. Ephemeral mode does not change service retention or prevent CLI diagnostic logging.
