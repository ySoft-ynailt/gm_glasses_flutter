// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:async';
import 'dart:typed_data';

import 'package:gm_glasses_flutter/gm/gm.dart';
import 'package:flutter_test/flutter_test.dart';

/// A tiny fake pair of glasses: answers system commands with STATUS 0,
/// plugin deliveries with a plugin ack, device info with JSON, and echoes
/// every channel-42 application message back on `0x29`.
GmLoopbackTransport fakeGlasses({bool silent = false, int brightnessStatus = 0}) {
  late GmLoopbackTransport t;
  final rx = GmFrameReassembler(onPacket: (req) {
    if (silent) return;
    GmPacket reply;
    if (req.serviceId == GmService.plugin && req.commandId == GmPlugin.deliverCommand) {
      reply = GmPacket(
        eventId: req.eventId,
        serviceId: req.serviceId,
        commandId: req.commandId,
        tlvs: [Tlv.int8(0), Tlv.int32(0)],
      );
      final msg = GmPluginMessage.tryParse(req.tlvs)!;
      if (msg.channel == 42) {
        // Echo back as an unsolicited uplink with its own event ID.
        final up = GmPacket(
          eventId: 200,
          serviceId: GmService.plugin,
          commandId: GmPlugin.uplinkCommand,
          tlvs: [Tlv.int16(42), Tlv.bytes(msg.data.reversed.toList())],
        );
        scheduleMicrotask(() => t.injectIncoming(up.toBytes()));
      }
    } else if (req.serviceId == GmService.system && req.commandId == 0x02) {
      reply = GmPacket(
        eventId: req.eventId,
        serviceId: 1,
        commandId: 2,
        tlvs: [Tlv.string('{"pver":2,"model":"GM-1","ver":"1.0.0","sn":"X1"}')],
      );
    } else if (req.serviceId == GmService.system && req.commandId == 0x0E) {
      reply = GmPacket(
        eventId: req.eventId,
        serviceId: 1,
        commandId: 0x0E,
        tlvs: [
          Tlv.status(brightnessStatus),
          if (brightnessStatus != 0) Tlv.string('rejected'),
        ],
      );
    } else {
      reply = GmPacket(
        eventId: req.eventId,
        serviceId: req.serviceId,
        commandId: req.commandId,
        tlvs: [Tlv.status(0)],
      );
    }
    for (final f in reply.toFrames(frameCeiling: 20)) {
      scheduleMicrotask(() => t.injectIncoming(f));
    }
  });
  t = GmLoopbackTransport(
    maxWriteBytes: 20, // pessimistic BLE write limit (MTU 23)
    onWrite: (bytes, _) => rx.feedFrame(bytes),
  );
  return t;
}

void main() {
  test('heartbeat round trip over a 20-byte link', () async {
    final t = fakeGlasses();
    final c = GmClient(t);
    await c.heartbeat();
    expect(t.written.single.length, 9);
    await c.close();
  });

  test('device info is parsed from STRING JSON', () async {
    final c = GmClient(fakeGlasses());
    final info = await c.deviceInfo();
    expect(info.model, 'GM-1');
    expect(info.serialNumber, 'X1');
    await c.close();
  });

  test('non-zero STATUS becomes GmStatusException with message', () async {
    final c = GmClient(fakeGlasses(brightnessStatus: 3));
    await expectLater(
      c.setBrightness(5),
      throwsA(isA<GmStatusException>()
          .having((e) => e.status, 'status', 3)
          .having((e) => e.namespace, 'namespace', GmStatusNamespace.system)
          .having((e) => e.message, 'message', contains('rejected'))),
    );
    await c.close();
  });

  test('fragmented HUD text is acked and uplink echo is routed to events', () async {
    final t = fakeGlasses();
    final c = GmClient(t);
    final echoes = <GmPluginMessage>[];
    final sub = c.pluginMessages.listen(echoes.add);

    final text = 'The quick brown fox jumps over the lazy dog ' * 4;
    await c.hudText(id: 1, x: 0, y: 0, width: 600, height: 100, text: text);
    // 11 body bytes per 20-byte frame.
    expect(t.written.length, greaterThan(15));
    expect(t.written.every((f) => f.length <= 20), isTrue);

    final status = await c.sendPluginMessage(42, [1, 2, 3]);
    expect(status, GmPluginStatus.ok);
    await Future<void>.delayed(Duration.zero);
    expect(echoes.single.channel, 42);
    expect(echoes.single.data, Uint8List.fromList([3, 2, 1]));

    await sub.cancel();
    await c.close();
  });

  test('a silent device times out and the event ID is released', () async {
    final c = GmClient(fakeGlasses(silent: true),
        requestTimeout: const Duration(milliseconds: 50));
    await expectLater(c.heartbeat(), throwsA(isA<GmTransportException>()));
    // The client must still be usable afterwards.
    await expectLater(c.heartbeat(), throwsA(isA<GmTransportException>()));
    await c.close();
  });

  test('disconnect fails pending requests', () async {
    final t = fakeGlasses(silent: true);
    final c = GmClient(t, requestTimeout: const Duration(seconds: 5));
    final f = c.heartbeat();
    // Attach the expectation before the link drops so the error is observed.
    final expectation = expectLater(f, throwsA(isA<GmTransportException>()));
    await t.close();
    await expectation;
  });

  test('empty packet is flow control, not the final ack', () async {
    late GmLoopbackTransport t;
    final rx = GmFrameReassembler(onPacket: (req) {
      final empty = GmPacket.raw(
        eventId: req.eventId,
        serviceId: req.serviceId,
        commandId: req.commandId,
        body: Uint8List(0),
      );
      final real = GmPacket(
        eventId: req.eventId,
        serviceId: req.serviceId,
        commandId: req.commandId,
        tlvs: [Tlv.int8(0), Tlv.int32(0)],
      );
      scheduleMicrotask(() => t.injectIncoming(empty.toBytes()));
      Timer(const Duration(milliseconds: 20), () => t.injectIncoming(real.toBytes()));
    });
    t = GmLoopbackTransport(onWrite: (b, _) => rx.feedFrame(b));
    final c = GmClient(t);
    final sw = Stopwatch()..start();
    final status = await c.sendPluginMessage(1, [0]);
    expect(status, 0);
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(15));
    await c.close();
  });
}
