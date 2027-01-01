## Kito 3.0.0

В настройках открой «Голос» и включи «Слушать в фоне по имени „Кито“». Закрой настройки и один раз нажми микрофон. Произнеси имя и команду одной фразой. Когда панель скрыта, микрофон остаётся включённым. Чтобы завершить сеанс, выбери «Остановить всё» в строке меню.

Mac распознаёт речь локально. Пока Kito ждёт обращения, запросы в Codex не уходят. Если распознавание сработает по ошибке, модель может получить текст команды и разрешённый контекст окна.

In Settings → Voice, turn on **Listen for “Kito” in the background**. Close settings and click the microphone once. Say the name and request in one phrase. Hiding the panel leaves the microphone on. Choose Stop everything in the menu bar to end the session.

Speech recognition runs on your Mac. Waiting for the name uses no Codex requests. A recognized command can send text and any approved window context to the selected model. Speech recognition can mishear a name.

# Голос / Voice

Нажми на микрофон один раз. Разреши распознавание речи и микрофон. Произнеси «Кито, открой калькулятор», дождись ответа и задай следующий вопрос. «Стой» и «Отмена» прерывают задачу. Чтобы закончить сеанс, выключи микрофон. В настройках голоса можно выбрать источник, чувствительность, голос и темп. Для Bluetooth сначала подключи гарнитуру в macOS.

Распознавание работает только на устройстве. Доступность зависит от версии macOS, выбранного языка и установленных ресурсов. Проверь «Системные настройки» → «Клавиатура» → «Диктовка». Если macOS не поддерживает локальную речь для выбранного языка, используй текст. При выборе облачной модели итоговый текст команды может уйти провайдеру.

## Signal and privacy

* Audio capture starts only after a direct request and authorization. The selected language is ru-RU or en-US. Kito checks local recognition availability and requires on-device recognition for every turn. It never falls back to network speech recognition. The planner may receive final transcripts according to its configuration.
* A Core Audio UID identifies the microphone. A missing explicitly selected microphone fails closed after bounded retries. The default input follows the system route. Engine configuration changes trigger reconnection. A long Bluetooth outage requires restarting the session.
* An AVAudioEngine input tap measures RMS with Accelerate. The UI reads a smoothed peak every 40 ms. Sensitivity changes the energy threshold for end-of-speech detection. After a partial result, 850 ms of quiet and 500 ms of stable text allow finalization. Requests renew at 50 seconds. Missing final results are discarded after a three-second grace period.
* Only an Apple Speech final transcript can enter the command pipeline. Local interruption phrases may cancel immediately from interim results. The audio stream is never written to disk. Turn and session counters invalidate late callbacks. Secure keyboard entry stops an active session when detected.
* Native voice processing is requested where available. Synthesized text matching is a secondary echo guard. Echo suppression and barge-in are best effort. Use headphones if speakers leak back into recognition. The amplitude indicator measures the microphone, not speaker output.
* The optional latency reading is the elapsed time from the latest above-threshold microphone sample to the final result. It includes endpointing and is not an inference benchmark.

## Verification

An arm64 Swift harness passed 18 text classification cases for interruption phrases and negative examples. This covers the command parser only. A real microphone session, the Russian speech asset, endpointing in noise, audio feedback and AirPods reconnection still need device testing.

On a Mac, verify that two consecutive phrases produce two submissions after one activation. Interrupt a spoken answer with “Stop”, then disconnect a selected microphone. Confirm that Kito never silently switches to another explicit input. Stop while reconnecting and check the macOS microphone indicator. Test denied permission and unavailable language assets without a network connection.

[Apple Speech local request](https://developer.apple.com/documentation/speech/sfspeechrecognitionrequest/requiresondevicerecognition) · [Voice processing](https://developer.apple.com/documentation/avfaudio/avaudioionode/setvoiceprocessingenabled(_:))
