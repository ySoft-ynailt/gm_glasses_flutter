// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../gm/gm.dart';
import '../gm/transport/ble_transport.dart';

/// App-level state: scanning, one connection, a log, last known status.
class GlassesController extends ChangeNotifier {
  final List<ScanResult> scanResults = [];
  final List<String> log = [];

  bool scanning = false;
  bool connecting = false;
  GmClient? client;
  GmBleTransport? _transport;
  GmDeviceInfo? info;
  GmDeviceStatus? status;
  StreamSubscription<GmPluginMessage>? _uplinkSub;

  bool get connected => client != null;

  void _log(String m) {
    final ts = DateTime.now().toIso8601String().substring(11, 23);
    log.add('$ts  $m');
    if (log.length > 300) log.removeAt(0);
    notifyListeners();
  }

  Future<bool> ensurePermissions() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final results = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
      final ok = results.values.every((s) => s.isGranted || s.isLimited);
      if (!ok) _log('Bluetooth permissions denied');
      return ok;
    }
    return true;
  }

  Future<void> scan({Duration duration = const Duration(seconds: 6)}) async {
    if (scanning) return;
    if (!await ensurePermissions()) return;
    scanning = true;
    scanResults.clear();
    notifyListeners();
    _log('scanning ${duration.inSeconds}s...');
    final sub = FlutterBluePlus.onScanResults.listen((results) {
      for (final r in results) {
        final i = scanResults.indexWhere((e) => e.device.remoteId == r.device.remoteId);
        if (i >= 0) {
          scanResults[i] = r;
        } else {
          scanResults.add(r);
        }
      }
      notifyListeners();
    });
    try {
      await FlutterBluePlus.startScan(timeout: duration);
      await Future<void>.delayed(duration);
      await FlutterBluePlus.stopScan();
    } catch (e) {
      _log('scan failed: $e');
    } finally {
      await sub.cancel();
      scanning = false;
      _log('scan done: ${scanResults.length} device(s)');
      notifyListeners();
    }
  }

  Future<void> connect(BluetoothDevice device) async {
    if (connecting) return;
    await disconnect();
    connecting = true;
    notifyListeners();
    _log('connecting to ${device.remoteId} ...');
    try {
      final t = await GmBleTransport.connect(device);
      final c = GmClient(t, log: _log);
      _transport = t;
      client = c;
      _uplinkSub = c.pluginMessages.listen(
          (m) => _log('uplink ch=${m.channel} ${m.data.length}B'));
      t.onDisconnected.then((_) {
        _log('link lost');
        _clear();
      });
      _log('connected, MTU write limit ${t.maxWriteBytes}B');
      await refreshInfo();
    } catch (e) {
      _log('connect failed: $e');
      _clear();
    } finally {
      connecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    final c = client;
    _clear();
    if (c != null) {
      await c.close();
      _log('disconnected');
    }
  }

  void _clear() {
    _uplinkSub?.cancel();
    _uplinkSub = null;
    client = null;
    _transport = null;
    info = null;
    status = null;
    notifyListeners();
  }

  /// Runs [action] against the client, logging errors instead of throwing.
  Future<void> run(String label, Future<void> Function(GmClient c) action) async {
    final c = client;
    if (c == null) {
      _log('$label: not connected');
      return;
    }
    try {
      await action(c);
    } on GmException catch (e) {
      _log('$label failed: ${e.message}');
    } catch (e) {
      _log('$label failed: $e');
    }
  }

  Future<void> refreshInfo() => run('deviceInfo', (c) async {
        info = await c.deviceInfo();
        _log('device: ${info!.model} fw ${info!.firmwareVersion}');
        await refreshStatus();
      });

  Future<void> refreshStatus() => run('deviceStatus', (c) async {
        status = await c.deviceStatus();
        _log('battery ${status!.battery}% brightness ${status!.brightness}');
        notifyListeners();
      });

  Future<void> heartbeat() => run('heartbeat', (c) async {
        final sw = Stopwatch()..start();
        await c.heartbeat();
        _log('heartbeat OK in ${sw.elapsedMilliseconds} ms');
      });

  Future<void> setBrightness(int level) => run('brightness', (c) async {
        await c.setBrightness(level);
        _log('brightness → $level');
      });

  Future<void> hudText(String text) => run('hudText', (c) async {
        await c.hudText(id: 1, x: 20, y: 20, width: 560, height: 120, text: text);
        _log('HUD text delivered (${text.length} chars)');
      });

  Future<void> hudClear() => run('hudClear', (c) => c.hudClear());

  Future<void> notify(String title, String body) => run('notify', (c) async {
        await c.send(GmNotification.push(
          id: DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
          appName: 'Ycommy',
          title: title,
          content: body,
          timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          packageName: 'com.ycommy.gmglasses',
        ));
        _log('notification sent');
      });

  Future<void> media(GmMediaOp op, {int? volume}) => run('media', (c) async {
        await c.send(GmSystem.media(op, volume: volume));
        _log('media ${op.name} OK');
      });

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}
