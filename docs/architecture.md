# Architecture

App/main.swift starts an accessory NSApplication. Desktop owns native windows, status item, event monitors and hotkey registration. Session coordinates a single task, a generation token and at most one checked continuation. Stop invalidates the token, cancels the worker, rejects outstanding confirmation and clears overlays. Late replies have to pass both task and generation checks. The published phase is supplemented by independent microphone, playback and visibility state.

Voice separates tap ingestion and on-device recognition from UI updates. AX observation is actor-isolated. The engine handles local intents first. A model turn can inspect an approved snapshot, issue one constrained JSON move, ask for consent, validate the foreground application and element again, act, then observe. The budget is ten turns with one malformed-output retry. Changed context is a weak progress signal, so model conclusions still require review.

Screenshots use ScreenCaptureKit for the selected window only. Only one capture is in flight per running task. Identical JPEGs are suppressed. The longest edge target is 800, 1200 or 1600 px with a thermal fallback. ModelClient uses an ephemeral URLSession, provider-specific payloads, scoped Keychain credentials and optional WebSocket turns. Native speech stays separate.

The Xcode target and direct Swift build share the same sources. Foundation, SwiftUI and Apple hardware APIs are used directly. There are no downloaded package dependencies.
