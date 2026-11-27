// Copyright (c) 2026 Ycommy. Licensed under the MIT License.
//
// flutter_blue_plus implementation of GmTransport for the phone-facing BLE
// link of GM glasses. Lives outside lib/ because it needs Flutter.
//
// Discovery follows the public integration guide: never hardcode handles,
// look for the service that exposes the 0x2021 (command downlink, write) and
// 0x2022 (response/event uplink, notify) characteristics, subscribe to the
// uplink, then negotiate a larger MTU so fewer physical frames are needed.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:gm_glasses_ble/gm_glasses_ble.dart';

/// 16-bit UUIDs of the GM command characteristics.
const String gmDownlinkUuid = '2021';
const String gmUplinkUuid = '2022';

/// Legacy GM control service UUID used by the official App's configuration.
/// Kept only as a hint for scan filtering; discovery does not depend on it.
const String gmLegacyServiceUuid = 'fb349b5f-8000-0080-0010-002020000000';

class GmBleTransport implements GmTransport {
  GmBleTransport._(this.device, this._downlink, this._uplink, this._mtu);

  final BluetoothDevice device;
  final BluetoothCharacteristic _downlink;
  final BluetoothCharacteristic _uplink;
  final int _mtu;

  final _incoming = StreamController<Uint8List>.broadcast();
  final _disconnected = Completer<void>();
  StreamSubscription<List<int>>? _valueSub;
  StreamSubscription<BluetoothConnectionState>? _stateSub;

  /// Connects to [device], discovers the GM characteristics and subscribes
  /// to notifications. Throws [GmTransportException] when the device does
  /// not expose the GM service.
  static Future<GmBleTransport> connect(
    BluetoothDevice device, {
    int requestedMtu = 247,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    await device.connect(timeout: timeout, autoConnect: false);
    var mtu = 23;
    try {
      mtu = await device.requestMtu(requestedMtu);
    } catch (_) {
      // iOS negotiates automatically; some stacks refuse the request.
      mtu = device.mtuNow;
    }

    final services = await device.discoverServices();
    BluetoothCharacteristic? down;
    BluetoothCharacteristic? up;
    for (final s in services) {
      for (final c in s.characteristics) {
        final short = c.uuid.str.toLowerCase();
        if (short == gmDownlinkUuid.toLowerCase() &&
            (c.properties.write || c.properties.writeWithoutResponse)) {
          down = c;
        } else if (short == gmUplinkUuid.toLowerCase() && c.properties.notify) {
          up = c;
        }
      }
      if (down != null && up != null) break;
    }
    if (down == null || up == null) {
      await device.disconnect();
      throw GmTransportException(
          'GM command characteristics 0x2021/0x2022 not found on ${device.remoteId}');
    }

    final t = GmBleTransport._(device, down, up, mtu);
    t._valueSub = up.onValueReceived.listen((v) {
      if (v.isNotEmpty) t._incoming.add(Uint8List.fromList(v));
    });
    await up.setNotifyValue(true);
    t._stateSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) t._markDisconnected();
    });
    return t;
  }

  @override
  GmTransportFraming get framing => GmTransportFraming.wholeFrames;

  /// ATT MTU minus the 3-byte write header. Frames larger than the SPP
  /// ceiling are never produced because GmClient clamps to 512.
  @override
  int get maxWriteBytes => _mtu - 3;

  @override
  Stream<Uint8List> get incoming => _incoming.stream;

  @override
  Future<void> get onDisconnected => _disconnected.future;

  @override
  Future<void> write(Uint8List bytes) {
    // Write Without Response keeps throughput up for fragmented scenes; the
    // GM layer has its own acknowledgements.
    final wwr = _downlink.properties.writeWithoutResponse;
    return _downlink.write(bytes, withoutResponse: wwr);
  }

  @override
  Future<void> close() async {
    await _valueSub?.cancel();
    await _stateSub?.cancel();
    try {
      await _uplink.setNotifyValue(false);
    } catch (_) {}
    await device.disconnect();
    _markDisconnected();
    await _incoming.close();
  }

  void _markDisconnected() {
    if (!_disconnected.isCompleted) _disconnected.complete();
  }
}

/// Scans for devices that advertise the legacy GM service or whose name
/// starts with [namePrefix]. Returns after [duration].
Future<List<ScanResult>> scanForGlasses({
  Duration duration = const Duration(seconds: 6),
  String namePrefix = '',
}) async {
  final found = <String, ScanResult>{};
  final sub = FlutterBluePlus.onScanResults.listen((results) {
    for (final r in results) {
      final name = r.advertisementData.advName;
      final hasService = r.advertisementData.serviceUuids
          .any((u) => u.str.toLowerCase() == gmLegacyServiceUuid);
      if (hasService || (namePrefix.isNotEmpty && name.startsWith(namePrefix))) {
        found[r.device.remoteId.str] = r;
      }
    }
  });
  await FlutterBluePlus.startScan(timeout: duration);
  await Future<void>.delayed(duration);
  await FlutterBluePlus.stopScan();
  await sub.cancel();
  return found.values.toList();
}
