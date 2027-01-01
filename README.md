![Kito](Resources/Cover-en.jpg)

English · [Русский](README.ru.md) · [Download](https://github.com/orva-dev/kito/releases/latest)

Enable background listening, then say “Kito, open Finder” while the panel is hidden. This experimental build runs in the menu bar on Apple Silicon Macs with macOS 15 or later. Built-in commands work without an account.

## Background voice control

In Settings → Voice, turn on **Listen for “Kito” in the background**. Close settings and click the microphone once. Say the name and request in one phrase. Hiding the panel leaves the microphone on. Choose Stop everything in the menu bar to end the session.

Speech recognition runs on your Mac. Waiting for the name uses no Codex requests. A recognized command can send text and any approved window context to the selected model. Speech recognition can mishear a name.

## ChatGPT subscription

Quit any previous Kito instance. Choose Models → Processing → ChatGPT subscription. Kito checks the Codex login method. If signed out, choose Sign in with ChatGPT and complete the browser flow. If Codex is using an API key, switch authentication in Codex first. Return to built-in commands to disconnect Kito without signing out other clients.

Install ChatGPT for Mac with its included Codex CLI or a recent standalone Codex CLI. Auto selects Luna for questions and Terra for controls or window context. You can also select a model manually or use the Codex default. Requests count toward your Codex limits. There is no automatic API fallback. Check sign-in only verifies the authentication method. Try a plain text question to verify inference. [Authentication](https://developers.openai.com/codex/auth/) · [Non-interactive mode](https://developers.openai.com/codex/noninteractive/)

## Install

Open the DMG and copy Kito to Applications. Alternatively, expand the binary ZIP. Quit any earlier instance from its menu bar icon before opening the new one. The local build uses an ad-hoc signature and has no notarization. If Gatekeeper blocks it, keep system protections enabled and build the reviewed sources in Xcode.

Choose English on the first page. You can skip all permissions and test “Open Calculator”. Use ⌃ Space or the menu bar symbol to show the panel. Click the manta for settings. Collapse with the chevron and expand with the keyboard icon. ⌘ D switches input while visible. Double Escape within one second stops the session when macOS delivers keyboard events. The menu also offers Stop everything.

## Try it

1. Try “Open Finder” in text mode. The built-in vocabulary is limited. [Command guide](docs/engine.md)
2. Click the mic once, approve microphone and speech access if desired and use the [voice guide](docs/audio.md). On-device speech support varies by language.
3. To use a planner, follow [model setup](docs/providers.md). Keys are optional for built-in commands. Window context starts disabled. Check every approval request.
4. To test screen guidance, grant Accessibility to the installed Kito app. Enable window context and Screen Recording only when you intend to share images.

## Build and test

Open Kito.xcodeproj with Xcode 16 or newer on Apple Silicon. Select Kito and My Mac, then Run. The tested toolchain was Xcode 27.3, Swift 6.4.4 in Swift 5 compatibility mode. The project links system frameworks directly.

    bash Scripts/test.sh
    bash Scripts/build.sh

The second command produces outputs/Kito.app, a ZIP and a DMG. Regenerate the brand exports only when changing artwork with swift Scripts/art.swift followed by python3 Scripts/icons.py. [Architecture](docs/architecture.md) · [Motion](docs/motion-spec.md) · [Reference audit](docs/reference-audit.md) · [License](LICENSE)
