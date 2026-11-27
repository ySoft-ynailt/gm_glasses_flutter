// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:async';
import 'dart:typed_data';

/// How a transport delivers incoming bytes.
enum GmTransportFraming {
  /// Each incoming chunk is exactly one physical GM frame (BLE notifications
  /// on the `0x2022` characteristic).
  wholeFrames,

  /// Incoming chunks are arbitrary slices of a byte stream (SPP, iAP2).
  byteStream,
}

/// Minimal link abstraction so the codec and client stay pure Dart and can be
/// unit-tested without Bluetooth. Implement it with `flutter_blue_plus`,
/// `flutter_reactive_ble`, an SPP socket, or a fake.
abstract class GmTransport {
  GmTransportFraming get framing;

  /// Largest single write this link accepts. GM frames are split so that no
  /// physical frame exceeds it (BLE: negotiated MTU minus 3 ATT bytes).
  int get maxWriteBytes;

  /// Incoming chunks. For [GmTransportFraming.wholeFrames] every event is one
  /// complete frame.
  Stream<Uint8List> get incoming;

  /// Completes when the link is gone.
  Future<void> get onDisconnected;

  Future<void> write(Uint8List bytes);

  Future<void> close();
}

/// In-memory transport for tests and demos. Feed device replies with
/// [injectIncoming]; inspect what the client sent through [written].
class GmLoopbackTransport implements GmTransport {
  GmLoopbackTransport({
    this.framing = GmTransportFraming.wholeFrames,
    this.maxWriteBytes = 512,
    this.onWrite,
  });

  @override
  final GmTransportFraming framing;

  @override
  final int maxWriteBytes;

  /// Optional hook invoked synchronously on every write (fake device logic).
  final void Function(Uint8List bytes, GmLoopbackTransport self)? onWrite;

  final List<Uint8List> written = [];
  final _incoming = StreamController<Uint8List>.broadcast();
  final _disconnected = Completer<void>();

  @override
  Stream<Uint8List> get incoming => _incoming.stream;

  @override
  Future<void> get onDisconnected => _disconnected.future;

  void injectIncoming(List<int> bytes) =>
      _incoming.add(Uint8List.fromList(bytes));

  @override
  Future<void> write(Uint8List bytes) async {
    written.add(bytes);
    onWrite?.call(bytes, this);
  }

  @override
  Future<void> close() async {
    if (!_disconnected.isCompleted) _disconnected.complete();
    await _incoming.close();
  }
}
