# gm_glasses_flutter

Native Flutter client for **MemoMind GM glasses** over BLE, by Ycommy.
Talks to the glasses directly — no official companion app in the loop —
using the public Bluetooth business protocol from
[memomind-open/plugin-open-platform](https://github.com/memomind-open/plugin-open-platform).

What it does today: scan, connect, device info/status, heartbeat, brightness,
notification card, media play/pause, text on the HUD through the Web Bridge
scene renderer. What it deliberately does not do: install or launch `.gmp`
plugins (that wire transaction is the one MemoMind keeps private).

## Run

```sh
flutter create . --platforms=android,ios --org com.ycommy   # adds android/ and ios/ once
flutter pub get
flutter test          # 56 published wire vectors + fragmentation + client behaviour
flutter run
```

Android: `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` and (API < 31) location are
requested at runtime by `permission_handler`; add them to
`android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30"/>
```

iOS: add `NSBluetoothAlwaysUsageDescription` to `ios/Runner/Info.plist`.

## Layout

```text
lib/gm/            protocol layer — pure Dart, no Flutter imports
  codec/           GM framing, checksum, fragmentation, TLVs
  commands/        typed builders: system, HUD/Web Bridge, notifications,
                   teleprompter, translation, media, audio, HOGP
  transport/       GmTransport interface, loopback (tests), flutter_blue_plus
  client.dart      request/response with event-ID correlation
lib/ui/            GlassesController (state) + HomePage (one screen)
test/              golden vectors from WIRE_EXAMPLES.md, fragmentation, client
```

The `lib/gm` folder is drop-in for FlutterFlow custom code: copy it into
your project's custom code folder and call `GmBleTransport.connect` /
`GmClient` from custom actions.

MIT © 2026 Ycommy.
