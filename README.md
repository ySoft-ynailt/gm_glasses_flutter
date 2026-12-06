# gm_glasses_ble

Built and maintained by [Ycommy](https://ycommy.com/en/solutions/smart-glasses-ble-app-development),
a software company in Dublin, Ireland, that builds companion apps for smart
glasses and Bluetooth LE devices.

A pure-Dart client for the **MemoMind GM glasses Bluetooth business
protocol**, written by the Ycommy team from the public specification in
[memomind-open/plugin-open-platform](https://github.com/memomind-open/plugin-open-platform)
(`GlassSDK/docs/PROTOCOL.md`, `HUD_PROTOCOL.md`, `DEVICE_BUSINESS_PROTOCOL.md`,
`AUDIO_PROTOCOL.md`, `BLUETOOTH_DEVELOPER_GUIDE.md`).

It lets a native Flutter / FlutterFlow app talk to the glasses **without the
official companion app**: query device info and status, change HUD settings,
draw text / shapes / GRAY_4 bitmaps through the Web Bridge renderer, push
notifications, drive the native teleprompter and translation UI, control
media, and consume the Opus microphone stream.

What it deliberately does *not* do: install, launch or replace a `.gmp`
plugin on the glasses. That wire transaction is the one part MemoMind keeps
private, and this package has no interest in reverse-engineering it.

## Status

Every one of the 56 byte-annotated vectors published in `WIRE_EXAMPLES.md`
decodes, re-encodes byte-for-byte, and — where a typed builder exists — is
reproduced by that builder. Fragmentation matches the documented 600-byte
example (frames of 512 + 116 bytes, checksums `7F 31` / `1B D1`).

Hardware validation is pending: we have not yet run this against physical
glasses. The public docs list release gaps on the firmware side (GATT
recording path not implemented, uplink frame size not negotiated with the
BLE MTU), so treat the recording transport as SPP/iAP2-only for now.

## Layout

```text
lib/
  gm_glasses_ble.dart          barrel
  src/codec/                   GM framing, checksum, fragmentation, TLVs
  src/commands/                typed request builders per service
  src/transport/               GmTransport interface + in-memory loopback
  src/client.dart              request/response client
flutterflow/
  gm_ble_transport.dart        flutter_blue_plus transport
  custom_actions/              FlutterFlow custom actions (scan, connect, ...)
test/                          golden vectors, fragmentation, client behaviour
example/main.dart              runnable demo against a fake device
```

The core has **no Flutter dependency**, so `dart test` runs anywhere.

## Quick start (plain Dart)

```dart
import 'package:gm_glasses_ble/gm_glasses_ble.dart';

// Any GmTransport works: BLE, SPP socket, or the loopback used in tests.
final client = GmClient(transport, log: print);

await client.heartbeat();
final info = await client.deviceInfo();        // model, firmware, MAC ...
await client.setBrightness(6);                 // 01/0E
await client.hudText(                          // Web Bridge channel 2
  id: 1, x: 20, y: 20, width: 560, height: 60,
  text: 'Hello from Ycommy',
);
await client.send(GmNotification.push(
  id: 42, appName: 'Ycommy', title: 'Build', content: 'CI is green',
  timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
));

client.pluginMessages.listen((m) => print('plugin ch=${m.channel} ${m.data}'));
```

`GmClient.send` returns a `GmReply`; a non-zero status throws
`GmStatusException` carrying the correct namespace (system STATUS vs plugin
INT8 — the protocol has two independent tables and they are easy to confuse).

## FlutterFlow

The `flutterflow/` folder lives in the
[GitHub repository](https://github.com/ySoft-ynailt/gm_glasses_flutter) and is
not part of the pub.dev package, because it depends on `flutter_blue_plus`.

1. Add `flutter_blue_plus` and `gm_glasses_ble` in
   *Settings → Project dependencies*.
2. Add `flutterflow/gm_ble_transport.dart` as a custom code file.
3. Create one custom action per function in
   `flutterflow/custom_actions/gm_glasses_actions.dart`
   (`gmScan`, `gmConnect`, `gmSetBrightness`, `gmHudText`, `gmNotify`,
   `gmMedia`, `gmDeviceStatus`, `gmLog`, `gmDisconnect`).
4. Wire them to buttons; every action returns a primitive (bool / int /
   String / List<String>) so it binds directly to app state.

Platform notes: on Android request `BLUETOOTH_SCAN` / `BLUETOOTH_CONNECT`
(and location on API < 31); on iOS add `NSBluetoothAlwaysUsageDescription`.
The official App uses iAP2 on iOS for the command stream; an independent iOS
client can only rely on BLE GATT, which is exactly the path this package
takes.

## Design notes

* **Framing.** Every physical frame repeats the 7-byte header and carries its
  own additive checksum; the 24-bit length is the *logical* length. The
  reassembler supports whole-frame delivery (BLE notifications) and byte
  streams (SPP/iAP2). For byte streams the sender's frame ceiling must be
  known because the physical length is not on the wire — a genuine weak spot
  of the spec.
* **Event IDs** are one byte and correlated together with service and
  command; IDs still pending are skipped.
* **Flow control.** An empty packet for a pending request is *not* the final
  ACK; the client keeps waiting.
* **Unsolicited `0x0F/0x29`** plugin uplinks bypass the response queue, as
  the spec requires.
* **JSON TLVs** are emitted with `jsonEncode` (no whitespace) which matches
  the firmware vectors exactly; key order in `GmNotification.push` is kept
  identical to the reference.

## Running the tests

```sh
dart pub get
dart test
dart run example/main.dart
```

## License

MIT © 2026 Ycommy. The protocol documentation this package is derived from is
published by MemoMind under the MemoMind Open Platform Terms; no code from
that repository is included here.
