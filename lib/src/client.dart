// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:async';
import 'dart:typed_data';

import 'codec/errors.dart';
import 'codec/frame.dart';
import 'codec/tlv.dart';
import 'commands/hud.dart';
import 'commands/request.dart';
import 'commands/system.dart';
import 'transport/transport.dart';

/// Request/response client for the GM command transport.
///
/// * allocates event IDs and correlates replies by `(eventId, service,
///   command)`;
/// * splits packets into physical frames that fit the link;
/// * reassembles incoming frames;
/// * routes unsolicited packets (plugin `0x29` uplinks, translation and
///   teleprompter events, screenshot chunks) to [events];
/// * treats an empty packet for a pending request as transport flow control,
///   not as the final acknowledgement.
class GmClient {
  GmClient(
    this.transport, {
    this.requestTimeout = const Duration(seconds: 3),
    this.frameCeiling = gmDefaultFrameCeiling,
    this.log,
  }) {
    _reassembler = GmFrameReassembler(
      onPacket: _onPacket,
      onError: (e) => log?.call('decode error: ${e.message}'),
      frameCeiling: frameCeiling,
    );
    _sub = transport.incoming.listen(_onBytes);
    transport.onDisconnected.then((_) => _failAll('link disconnected'));
  }

  final GmTransport transport;
  final Duration requestTimeout;

  /// Physical frame ceiling used by the *glasses* when they fragment uplinks
  /// (needed only for byte-stream transports).
  final int frameCeiling;

  final void Function(String message)? log;

  late final GmFrameReassembler _reassembler;
  late final StreamSubscription<Uint8List> _sub;
  final _events = StreamController<GmPacket>.broadcast();
  final _pending = <_PendingKey, _Pending>{};
  int _nextEvent = 1;

  /// Unsolicited packets from the glasses.
  Stream<GmPacket> get events => _events.stream;

  /// Application messages from the running glasses plugin (`0x0F/0x29`).
  Stream<GmPluginMessage> get pluginMessages => events
      .where((p) =>
          p.serviceId == GmService.plugin &&
          p.commandId == GmPlugin.uplinkCommand)
      .map((p) => GmPluginMessage.tryParse(p.tlvs))
      .where((m) => m != null)
      .cast<GmPluginMessage>();

  /// Web Bridge frame-status uplinks (channel `0x0104`).
  Stream<GmFrameStatus> get frameStatus => pluginMessages
      .where((m) => m.channel == GmHud.channelFrameStatus)
      .map((m) => GmFrameStatus.tryParse(m.data))
      .where((s) => s != null)
      .cast<GmFrameStatus>();

  /// Sends [request] and waits for its reply. Throws [GmStatusException] on a
  /// non-zero status unless [checkStatus] is false, and
  /// [GmTransportException] on timeout or disconnect.
  Future<GmReply> send(
    GmRequest request, {
    Duration? timeout,
    bool checkStatus = true,
  }) async {
    final eventId = _allocateEvent();
    final packet = request.toPacket(eventId);
    final frames = packet.toFrames(frameCeiling: _writeCeiling);
    log?.call('→ $request ev=$eventId (${frames.length} frame(s), '
        '${packet.logicalLength} logical bytes)');

    if (request.reply == GmReplyKind.fireAndForget) {
      for (final f in frames) {
        await transport.write(f);
      }
      return GmReply(packet, request.reply);
    }

    final key = _PendingKey(eventId, request.serviceId, request.commandId);
    final pending = _Pending(request.reply);
    _pending[key] = pending;
    try {
      for (final f in frames) {
        await transport.write(f);
      }
      final reply = await pending.completer.future
          .timeout(timeout ?? requestTimeout, onTimeout: () {
        throw GmTransportException('timeout waiting for reply to $request');
      });
      log?.call('← $reply');
      if (checkStatus) reply.ensureSuccess();
      return reply;
    } finally {
      _pending.remove(key);
    }
  }

  // Convenience wrappers ---------------------------------------------------

  Future<void> heartbeat() => send(GmSystem.heartbeat()).then((_) {});

  Future<GmDeviceInfo> deviceInfo() async {
    final r = await send(GmSystem.deviceInfo());
    final j = r.json;
    if (j == null) throw GmDecodeException('deviceInfo reply carries no JSON');
    return GmDeviceInfo(j);
  }

  Future<GmDeviceStatus> deviceStatus() async {
    final r = await send(GmSystem.deviceStatus());
    final j = r.json;
    if (j == null) throw GmDecodeException('deviceStatus reply carries no JSON');
    return GmDeviceStatus(j);
  }

  Future<void> setBrightness(int level) =>
      send(GmSystem.brightness(level)).then((_) {});

  /// Sends an application message and returns the plugin INT8 status.
  Future<int> sendPluginMessage(int channel, List<int> data) async {
    final r = await send(GmPlugin.send(channel, data), checkStatus: false);
    return r.status;
  }

  /// Draws a text box through the Web Bridge renderer and waits for the
  /// delivery acknowledgement.
  Future<void> hudText({
    required int id,
    required int x,
    required int y,
    required int width,
    required int height,
    required String text,
    int border = 0,
    int radius = 0,
  }) =>
      send(GmHud.text(
        id: id,
        x: x,
        y: y,
        width: width,
        height: height,
        border: border,
        radius: radius,
        text: text,
      )).then((_) {});

  Future<void> hudClear() => send(GmHud.clear()).then((_) {});

  /// Releases the transport and fails every pending request.
  Future<void> close() async {
    await _sub.cancel();
    _failAll('client closed');
    await _events.close();
    await transport.close();
  }

  // Internals --------------------------------------------------------------

  int get _writeCeiling => transport.maxWriteBytes
      .clamp(gmEnvelopeBytes + 1, gmDefaultFrameCeiling)
      .toInt();

  int _allocateEvent() {
    // Event IDs are one byte; skip IDs that are still pending.
    for (var i = 0; i < 256; i++) {
      final id = _nextEvent;
      _nextEvent = _nextEvent >= 0xFF ? 1 : _nextEvent + 1;
      if (!_pending.keys.any((k) => k.eventId == id)) return id;
    }
    throw GmTransportException('no free event IDs (256 requests pending)');
  }

  void _onBytes(Uint8List chunk) {
    switch (transport.framing) {
      case GmTransportFraming.wholeFrames:
        _reassembler.feedFrame(chunk);
      case GmTransportFraming.byteStream:
        _reassembler.feedStream(chunk);
    }
  }

  void _onPacket(GmPacket p) {
    // Unsolicited plugin uplinks never share the response queue.
    if (p.serviceId == GmService.plugin && p.commandId == GmPlugin.uplinkCommand) {
      _events.add(p);
      return;
    }
    final key = _PendingKey(p.eventId, p.serviceId, p.commandId);
    final pending = _pending[key];
    if (pending == null) {
      _events.add(p);
      return;
    }
    if (p.body.isEmpty) {
      // Flow control while a fragmented message is still in flight.
      log?.call('flow-control ack for ev=${p.eventId}');
      return;
    }
    List<Tlv> tlvs;
    try {
      tlvs = p.tlvs;
    } on GmDecodeException catch (e) {
      pending.completer.completeError(e);
      return;
    }
    log?.call('reply ev=${p.eventId} tlvs=${tlvs.length}');
    pending.completer.complete(GmReply(p, pending.kind));
  }

  void _failAll(String reason) {
    for (final p in _pending.values) {
      if (!p.completer.isCompleted) {
        p.completer.completeError(GmTransportException(reason));
      }
    }
    _pending.clear();
    _reassembler.reset();
  }
}

class _PendingKey {
  const _PendingKey(this.eventId, this.serviceId, this.commandId);

  final int eventId;
  final int serviceId;
  final int commandId;

  @override
  bool operator ==(Object o) =>
      o is _PendingKey &&
      o.eventId == eventId &&
      o.serviceId == serviceId &&
      o.commandId == commandId;

  @override
  int get hashCode => Object.hash(eventId, serviceId, commandId);
}

class _Pending {
  _Pending(this.kind);

  final GmReplyKind kind;
  final completer = Completer<GmReply>();
}
