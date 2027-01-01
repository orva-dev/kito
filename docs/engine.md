# Computer control

The coordinator in ComputerUse/Engine.swift invalidates a generation at stop and on each new task. The host also cancels the Swift task and handles physical input. A stale model response cannot resume execution. Stopping does not undo a completed OS action. A drag releases its button on cancellation.

## Local commands

- «Открой калькулятор», “Open Safari”, “Open Finder”. Launch success requires the requested bundle to become active.
- «Открой калькулятор и посчитай 157 умножить на 38». For unsigned integers up to six digits, Kito sends keypad input and looks for the independently calculated result in Calculator’s accessibility tree. Keep Calculator in basic mode. This workflow clears its current input.
- «Открой Safari и найди официальный сайт Apple». Kito checks the web area’s HTTPS host and title. This command explicitly navigates online, including when the model runs locally.
- «Покажи, где включается тёмная тема». Opens the Appearance pane and looks for a matching control. macOS versions may vary in accessible labels and Settings routing.
- «Обведи Отмена», “Underline Save”. Matches visible accessibility text by substring. Marks disappear after five seconds or with «Убери подсказки».
- «Открой заметки и создай список покупок: сыр, хлеб». Requires confirmation. Uses a blank Notes editor only and checks its content. Without items only the title is inserted. Notes may sync according to the user’s account settings.
- “Create a document” opens a new TextEdit document after approval. “Open file ~/Documents/example.txt” supports readable non-hidden local paths under the home directory with a small document and image extension allowlist. Review the resolved path in the prompt. iCloud-managed files may require downloading.

## Model-driven control

With window sharing off, the planner receives the request and user preferences without a window tree or screenshot. It can answer, request approval to launch an app or request a Safari HTTPS navigation. Kito still sends the user’s text to the selected provider.

With window sharing enabled, Accessibility is required. Kito requests task-specific approval for a window before sending context. This includes accessible labels, window titles in the active app and, for selection queries, selected text. If Screen Recording access was already granted, a single-window ScreenCaptureKit JPEG accompanies changed frames. The pointer and panel are separate windows. There is no background capture or recording file. The image is downscaled according to profile and thermal state. At most one capture is requested at a time. Duplicate JPEGs are suppressed. The dashboard reports requested captures completed in the last ten seconds divided by ten.

Secure input, recognized sensitive fields and excluded applications block observation. Detection depends on app-provided accessibility metadata. A scanned tree is limited to 240 elements with a time budget. Sensitive information in documents, notifications inside a window, images or custom controls can escape detection. Keep sharing disabled around private content and avoid approving untrusted windows. Cloud providers may retain submitted data.

The model chooses one structured move per step. No shell tool, free-form shortcut, arbitrary script or raw pixel coordinates are available. Each model mutation requires separate confirmation. Text entry requires a focused editable control. Accessibility presses take priority. Fallback pointer events require an exact hit test. The guide overlay is click-through and uses global point coordinates. The cursor illustration does not provide independent hardware input.

After an action, Kito observes the UI again. Unchanged accessibility summaries block a completion reply. A changed summary alone cannot prove an arbitrary user goal succeeded. Inspect results, especially before approving another action. The planner can be misled by malicious content even though its instructions treat page text as untrusted. A maximum of ten steps, at most two identical requests and one JSON repair attempt bound each task. A mismatch in focus or target geometry stops work. UI trees can be incomplete, especially for menus, games and custom canvases. The sketch overlay is a preset curve, not an arbitrary freehand editor. Pointer approach is animated. Drag trajectory and selection-range visualization remain limited.

## Repeatable checks

Run in the repository root on an Apple Silicon Mac with Xcode.

    swiftc -swift-version 5 -target arm64-apple-macosx15 ComputerUse/*.swift Tests/EngineTests.swift -o /tmp/KitoAgentCheck
    /tmp/KitoAgentCheck

Add --calculator for a live test. It launches Calculator and replaces the current calculation. The command runner and the installed app have different macOS permissions. Do not grant broad access to a terminal just to run a test.

The local command runner passed parsing, blocked-app, stale response and denied confirmation checks. Its Accessibility and Screen Recording preflights returned false. Launch Services could not launch the installed Calculator from that runner, so arithmetic and GUI verification remain unconfirmed.
