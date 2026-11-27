// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

/// Pure-Dart client for the MemoMind GM glasses Bluetooth business protocol.
///
/// The package is layered so that everything except the radio can run in
/// plain `dart test`:
///
/// * `codec/` — GM framing, additive checksum, fragmentation, TLVs;
/// * `commands/` — typed builders for the public services (system, HUD /
///   Web Bridge scene, translation, teleprompter, notifications, HOGP) and
///   the raw recording-transport control bytes and Opus stream parser;
/// * `transport/` — the link abstraction plus an in-memory loopback;
/// * `client.dart` — request/response correlation on top of a transport.
///
/// A `flutter_blue_plus` transport and FlutterFlow custom actions live in
/// `flutterflow/` because they need the Flutter SDK.
library;

export 'src/client.dart';
export 'src/codec/errors.dart';
export 'src/codec/frame.dart';
export 'src/codec/tlv.dart';
export 'src/commands/audio.dart';
export 'src/commands/hud.dart';
export 'src/commands/native_apps.dart';
export 'src/commands/request.dart';
export 'src/commands/system.dart';
export 'src/transport/transport.dart';
