# Interaction audit · macOS

Read [Meet Skydive](https://openai.com/index/meet-skydive/) and [Using Skydive](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows). The [public demo](https://www.youtube.com/watch?v=PTuBIC_1tmc) returned a player shell. Searches for additional recordings yielded no usable frame sequence. No reference frame, spring constant, font weight, pointer trajectory or duration was measured. There are no numeric visual estimates from a recording.

| Topic | Public description | Kito decision |
| --- | --- | --- |
| Entry and placement | Top center, draggable to top corners, hover close | Nonactivating panel, manual snap, visible close in compact mode |
| Input | Typed requests, mic, ⌘ D, corrections | One mic session, interim text, local interruption detection, explicit submission |
| Feedback | Separate pointer, drawings, notes | Blue pointer and timed click-through overlays, no second hardware cursor |
| Stop | Physical takeover, Stop, two Esc presses | Cancel on physical input when received, require fresh intent to retry |
| Appearance | No measured layout or curves | See motion-spec.md for independent design values |

QA used actual Mac application windows and separate bitmap renders of the SwiftUI panel. The macOS native field was missing from ImageRenderer output and visible in NSHostingView and the actual window. The icon seam, confirmation heading and shadow were refined. No reference overlay comparison or side-by-side recording was possible.
