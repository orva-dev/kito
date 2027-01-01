# Motion specification

All numbers are Kito design choices. MotionTokens holds SwiftUI timings. The 184 × 44 pt voice panel and 444 × 56 pt editor share a continuous 22 pt corner. A 14 pt outer allowance keeps the shadow clear. An 8 pt inset precedes controls in the editor. Input uses 15 pt system type, replies 13 pt and icons 15 pt medium. The panel uses regular material behind an adjustable system surface.

Appearance uses a 340 ms spring, 0.92 scale, 8 pt upward origin and an opacity ramp. Width expands in 360 ms, collapses in 270 ms and retains the top edge. The host shrinks after 275 ms. Hover takes 130 ms and press takes 90 ms to 0.96 scale. Dismiss fades upward over 210 ms. Reduce Motion removes panel interpolation and pointer travel. Reduce Transparency uses an opaque fill.

Voice uses measured microphone energy. The manta shifts gaze during execution, bends its wings with amplitude, blinks and lifts on completion. Idle updates are capped at 15 Hz. The thinking symbol pulses. Pointer travel uses ease-in-out from 120 to 480 ms before action speed scaling. Guidance expires after five seconds. Motion values describe intended animations, not measured presentation latency.
