## Kito 3.0.0

В настройках открой «Голос» и включи «Слушать в фоне по имени „Кито“». Закрой настройки и один раз нажми микрофон. Произнеси имя и команду одной фразой. Когда панель скрыта, микрофон остаётся включённым. Чтобы завершить сеанс, выбери «Остановить всё» в строке меню.

Mac распознаёт речь локально. Пока Kito ждёт обращения, запросы в Codex не уходят. Если распознавание сработает по ошибке, модель может получить текст команды и разрешённый контекст окна.

In Settings → Voice, turn on **Listen for “Kito” in the background**. Close settings and click the microphone once. Say the name and request in one phrase. Hiding the panel leaves the microphone on. Choose Stop everything in the menu bar to end the session.

Speech recognition runs on your Mac. Waiting for the name uses no Codex requests. A recognized command can send text and any approved window context to the selected model. Speech recognition can mishear a name.

# 0.2.0 · 2027-01-01

Added a ChatGPT subscription provider via the installed Codex CLI. Includes browser login for signed-out clients, auth checks, API-key rejection and cancellation. No Codex binaries are bundled.

# 0.1.0 · 2027-01-01

First Apple Silicon developer preview. Adds a native top panel, Russian and English setup, local commands, on-device voice sessions, optional model planning, window annotations, action review and diagnostics. See docs/feature-parity.md before enabling access to other apps.
