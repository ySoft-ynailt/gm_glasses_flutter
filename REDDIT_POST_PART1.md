**MemoMind SDK — what we could verify today without a developer whitelist (Part 1)**

Hey everyone,

Quick follow-up on this morning's post. My team at Ycommy went through the repository, and we deliberately limited ourselves to the part that anyone can test right now, without any special access from MemoMind.

Repo: https://github.com/memomind-open/plugin-open-platform

**Two ways in, only one is open today**

The SDK has two sides. One is plugins that run *inside* MemoMind's own companion app, in a WebView (`.mmpkg`), plus native plugins that the app installs on the glasses (`.gmp`). Loading those on real hardware goes through the app's Developer Workbench, which applies account and permission checks and only accepts sideloading in Debug builds. In practice, that path needs MemoMind to enable your account. We are waiting for that.

The other side is what got our attention: the Bluetooth business protocol is documented in full — frame format, checksums, TLVs, HUD drawing, notifications, teleprompter, translation, media controls, the microphone stream — and the docs are explicit that this link has no whitelist and no client authentication. Anyone with a phone and a pair of glasses can talk to them directly, no companion app involved. The only thing they keep private is the transaction that installs a `.gmp` on the glasses.

So that is where we started.

**What we built**

A native Flutter app (Dart, `flutter_blue_plus`) that implements the GM protocol from the published spec — not from their reference code, on purpose. It does scan, connect, device info and status, heartbeat, brightness, notification cards, media play/pause, and text on the HUD via the scene channels, with a live log of every frame in and out. The protocol layer is pure Dart with no Flutter imports, so it drops into FlutterFlow custom code as-is.

**What we verified — and what we did not**

MemoMind publishes 56 example packets, byte by byte, with their checksums. Our test suite (82 tests, all passing) checks that:

- every one of the 56 packets decodes and re-encodes to the exact same bytes;
- every command we implemented (brightness, HUD text/rectangle/line/bitmap, notification, teleprompter, translation, media, audio processing, ring gateway) produces the reference bytes;
- fragmentation matches their worked example (a 600-byte message splits into 512 + 116 bytes with checksums `7F 31` / `1B D1`), down to a BLE write limit of 20 bytes;
- reassembly works from whole BLE notifications and from raw byte streams, including resynchronisation after garbage;
- the client handles timeouts, disconnects, flow-control empty packets and unsolicited plugin messages the way the spec describes.

To be clear about what this proves: our code speaks the protocol exactly as documented. The device in the tests is a simulator that answers exactly as the docs say. We have **not** yet connected to physical glasses — service UUID on shipped firmware, MTU behaviour and response timing are Part 2, and they are the part where surprises usually live.

**What is on hold**

Building apps *inside* the MemoMind app (the WebView plugin model, with its permission system, storage, audio capture and the Web Bridge renderer) needs the developer whitelist with credentials. As soon as MemoMind opens that up, we will cover it. Until then, the direct BLE route is the only one a third-party developer can actually exercise — and the fact that it exists at all, fully documented, is the most interesting thing in this release.

**Code**

https://github.com/ycommy/gm_glasses_flutter — MIT. `flutter test` runs the whole suite without hardware.

Happy coding — hardware results on Friday.

*(Disclaimer: This post was translated into English using AI to ensure technical clarity.)*
