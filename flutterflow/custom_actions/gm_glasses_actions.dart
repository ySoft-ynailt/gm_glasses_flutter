// Copyright (c) 2026 Ycommy. Licensed under the MIT License.
//
// FlutterFlow custom actions for GM glasses.
//
// Paste each top-level function below into its own FlutterFlow custom action
// (Settings > Custom Code > Custom Actions). FlutterFlow requires one action
// per file, so split accordingly and keep the shared `_GmSession` helper in a
// custom code file that every action imports. The pubspec dependencies are:
//
//   flutter_blue_plus: ^1.35.0
//   gm_glasses_ble:
//     git:
//       url: https://github.com/ycommy/gm_glasses_ble.git
//
// Everything here is UI-agnostic; the actions return simple types so they
// can be bound to FlutterFlow app state without custom data types.

import 'dart:convert';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:gm_glasses_ble/gm_glasses_ble.dart';

import '../gm_ble_transport.dart';

/// Process-wide session so separate custom actions share one connection.
class _GmSession {
  static GmClient? client;
  static GmBleTransport? transport;
  static final List<String> log = [];

  static GmClient require() {
    final c = client;
    if (c == null) {
      throw GmTransportException('not connected: call gmConnect first');
    }
    return c;
  }
}

/// Scans for glasses and returns `remoteId|name` strings for a dropdown.
Future<List<String>> gmScan({int seconds = 6}) async {
  final results = await scanForGlasses(duration: Duration(seconds: seconds));
  return [
    for (final r in results)
      '${r.device.remoteId.str}|${r.advertisementData.advName}',
  ];
}

/// Connects to a scanned device and returns the device-info JSON as a string
/// (empty string on failure; check `gmLastError`).
Future<String> gmConnect(String remoteId) async {
  try {
    await gmDisconnect();
    final device = BluetoothDevice.fromId(remoteId);
    final transport = await GmBleTransport.connect(device);
    final client = GmClient(transport, log: (m) {
      _GmSession.log.add(m);
      if (_GmSession.log.length > 200) _GmSession.log.removeAt(0);
    });
    _GmSession.transport = transport;
    _GmSession.client = client;
    final info = await client.deviceInfo();
    return jsonEncode(info.raw);
  } catch (e) {
    _GmSession.log.add('connect failed: $e');
    return '';
  }
}

Future<void> gmDisconnect() async {
  final c = _GmSession.client;
  _GmSession.client = null;
  _GmSession.transport = null;
  if (c != null) await c.close();
}

/// Returns the device-status JSON (battery, brightness, position, ...).
Future<String> gmDeviceStatus() async {
  final s = await _GmSession.require().deviceStatus();
  return jsonEncode(s.raw);
}

/// Sets HUD brightness (0–10). Returns true on STATUS 0.
Future<bool> gmSetBrightness(int level) async {
  try {
    await _GmSession.require().setBrightness(level);
    return true;
  } on GmException catch (e) {
    _GmSession.log.add('brightness: $e');
    return false;
  }
}

/// Draws a text box through the Web Bridge renderer, which must already be
/// running on the glasses (started from the official App). Returns the
/// plugin status (0 = delivered).
Future<int> gmHudText(
  int objectId,
  int x,
  int y,
  int width,
  int height,
  String text,
) async {
  try {
    final reply = await _GmSession.require().send(
      GmHud.text(id: objectId, x: x, y: y, width: width, height: height, text: text),
      checkStatus: false,
    );
    return reply.status;
  } on GmException catch (e) {
    _GmSession.log.add('hudText: $e');
    return -1;
  }
}

/// Clears the Web Bridge scene.
Future<int> gmHudClear() async {
  try {
    final reply =
        await _GmSession.require().send(GmHud.clear(), checkStatus: false);
    return reply.status;
  } on GmException catch (e) {
    _GmSession.log.add('hudClear: $e');
    return -1;
  }
}

/// Pushes a native notification card. [timestampSeconds] follows the App's
/// local-seconds convention.
Future<bool> gmNotify(
  String appName,
  String title,
  String content,
  int timestampSeconds,
) async {
  try {
    await _GmSession.require().send(GmNotification.push(
      id: DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
      appName: appName,
      title: title,
      content: content,
      timestamp: timestampSeconds,
      packageName: 'com.ycommy.gmglasses',
    ));
    return true;
  } on GmException catch (e) {
    _GmSession.log.add('notify: $e');
    return false;
  }
}

/// Native media control: "play", "pause", "up", "down", "mute" or a
/// number 0–100 for absolute volume.
Future<bool> gmMedia(String op) async {
  GmRequest req;
  final volume = int.tryParse(op);
  if (volume != null) {
    req = GmSystem.media(GmMediaOp.setVolume, volume: volume);
  } else {
    req = switch (op) {
      'play' => GmSystem.media(GmMediaOp.play),
      'pause' => GmSystem.media(GmMediaOp.pause),
      'up' => GmSystem.media(GmMediaOp.volumeUp),
      'down' => GmSystem.media(GmMediaOp.volumeDown),
      'mute' => GmSystem.media(GmMediaOp.mute),
      _ => throw GmEncodeException('unknown media op "$op"'),
    };
  }
  try {
    await _GmSession.require().send(req);
    return true;
  } on GmException catch (e) {
    _GmSession.log.add('media: $e');
    return false;
  }
}

/// Last log lines, newest last. Bind to a ListView for on-device debugging.
Future<List<String>> gmLog() async => List.of(_GmSession.log);
