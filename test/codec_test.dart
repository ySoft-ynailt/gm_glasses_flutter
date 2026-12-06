// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:typed_data';

import 'package:gm_glasses_ble/gm_glasses_ble.dart';
import 'package:test/test.dart';

import 'wire_vectors.dart';

Uint8List hex(String s) => Uint8List.fromList([
      for (final b in s.split(RegExp(r'\s+')).where((b) => b.isNotEmpty))
        int.parse(b, radix: 16)
    ]);

String toHex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');

/// Decodes exactly one packet from a list of whole frames.
GmPacket decodeFrames(List<Uint8List> frames) {
  GmPacket? out;
  final r = GmFrameReassembler(
    onPacket: (p) => out = p,
    onError: (e) => fail('decode error: $e'),
  );
  for (final f in frames) {
    r.feedFrame(f);
  }
  expect(out, isNotNull, reason: 'no packet produced');
  return out!;
}

void main() {
  group('published wire vectors', () {
    for (final entry in wireVectors.entries) {
      test(entry.key, () {
        final bytes = hex(entry.value.$2);
        final packet = decodeFrames([bytes]);
        // Checksum, logical length and header consistency are verified by the
        // reassembler; the TLV stream must parse without error. Commands with
        // no parameters (heartbeat, device info, stop...) are a bare 9-byte
        // frame and legitimately carry no TLVs.
        if (bytes.length > 9) expect(packet.tlvs, isNotEmpty);
        expect(packet.eventId, 1);
        // Round trip: re-encoding must reproduce the published bytes exactly.
        expect(toHex(packet.toBytes()), toHex(bytes));
      });
    }
  });

  group('typed builders reproduce the reference vectors', () {
    String enc(GmRequest r) => toHex(r.toPacket(1).toBytes());
    String vec(String title) => wireVectors[title]!.$2;

    test('system', () {
      expect(enc(GmSystem.heartbeat()), vec('Heartbeat'));
      expect(enc(GmSystem.deviceInfo()), vec('Device information'));
      expect(enc(GmSystem.deviceStatus()), vec('Device status'));
      expect(enc(GmSystem.brightness(5)), vec('Brightness 5'));
      expect(enc(GmSystem.autoBrightness(true)), vec('Automatic brightness on'));
      expect(enc(GmSystem.screenHeight(4)), vec('HUD vertical position 4'));
      expect(enc(GmSystem.opticalDistance(4)), vec('HUD optical distance 4'));
      expect(enc(GmSystem.screenshotRequest()), vec('Screenshot request'));
      expect(
        enc(GmSystem.recordingProcessing(
            noiseReduction: true, pickup: GmPickupMode.frontFixed)),
        vec('Audio ENC and forward pickup'),
      );
      expect(enc(GmSystem.recordingProcessing(noiseReduction: false)),
          vec('Audio raw processing'));
      expect(enc(GmSystem.media(GmMediaOp.play)), vec('Media play'));
      expect(enc(GmSystem.media(GmMediaOp.pause)), vec('Media pause'));
      expect(enc(GmSystem.media(GmMediaOp.setVolume, volume: 50)),
          vec('Media volume 50 percent'));
    });

    test('translation', () {
      expect(enc(GmTranslation.start('Demo')), vec('Translation start'));
      expect(enc(GmTranslation.finalResult('Hello', 'Hi')),
          vec('Translation final text'));
      expect(enc(GmTranslation.stop()), vec('Translation stop'));
    });

    test('teleprompter', () {
      expect(
        enc(GmTeleprompter.start(width: 600, height: 350, preview: true)),
        vec('Teleprompter start'),
      );
      expect(enc(GmTeleprompter.text(['Hello'])), vec('Teleprompter text'));
      expect(enc(GmTeleprompter.highlight(0, 5)), vec('Teleprompter highlight'));
      expect(enc(GmTeleprompter.stop()), vec('Teleprompter stop'));
    });

    test('notification', () {
      expect(
        enc(GmNotification.push(
          id: 1,
          appName: 'Demo',
          title: 'SDK',
          content: 'Hello',
          timestamp: 0,
          packageName: 'example.sdk',
        )),
        vec('Notification'),
      );
    });

    test('web bridge scene', () {
      expect(enc(GmHud.clear()), vec('Web Bridge clear'));
      expect(
        enc(GmHud.text(id: 1, x: 10, y: 20, width: 200, height: 40, text: 'Hi')),
        vec('Web Bridge text Hi'),
      );
      expect(
        enc(GmHud.rectangle(id: 2, x: 10, y: 20, width: 200, height: 40)),
        vec('Web Bridge rectangle'),
      );
      expect(enc(GmHud.line(id: 3, x1: 0, y1: 0, x2: 100, y2: 50)),
          vec('Web Bridge line'));
      expect(
        enc(GmHud.bitmap(x: 0, y: 0, width: 2, height: 2, pixels: [0xF0, 0x0F])),
        vec('Web Bridge bitmap'),
      );
      expect(enc(GmHud.delete(1)), vec('Web Bridge delete object'));
      expect(
        enc(GmHud.lz4Bitmap(
            x: 0, y: 0, width: 2, height: 2, lz4Block: [0x20, 0xF0, 0x0F])),
        vec('Web Bridge LZ4 bitmap'),
      );
      expect(enc(GmHud.frameBegin(frameId: 1, tileCount: 1)),
          vec('Web Bridge frame begin'));
      expect(
        enc(GmHud.frameTile(
          frameId: 1,
          tileIndex: 0,
          x: 0,
          y: 0,
          width: 2,
          height: 2,
          lz4Block: [0x20, 0xF0, 0x0F],
        )),
        vec('Web Bridge framed LZ4 tile'),
      );
    });

    test('hogp', () {
      expect(enc(GmHogp.control({'op': 'query_cap'})), vec('HOGP capabilities'));
      expect(
        enc(GmHogp.gatt({'seq': 12, 'op': 'read', 'list_id': 1, 'value_handle': 37})),
        vec('HOGP read'),
      );
    });
  });

  group('fragmentation', () {
    test('600 x A on channel 1 splits into 512 + 116 byte frames', () {
      final packet = GmPlugin.send(1, List.filled(600, 0x41)).toPacket(1);
      expect(packet.logicalLength, 0x00026B);
      final frames = packet.toFrames();
      expect(frames.length, 2);
      expect(frames[0].length, 512);
      expect(frames[1].length, 116);
      expect(toHex(frames[0].sublist(0, 17)),
          'FA 00 02 6B 01 0F 28 07 00 00 02 00 01 01 00 02 58');
      expect(toHex(frames[0].sublist(510)), '7F 31');
      expect(toHex(frames[1].sublist(0, 7)), '01 00 02 6B 01 0F 28');
      expect(toHex(frames[1].sublist(114)), '1B D1');

      // Whole-frame reassembly.
      final back = decodeFrames(frames);
      expect(back.body, packet.body);
      final msg = GmPluginMessage.tryParse(back.tlvs)!;
      expect(msg.channel, 1);
      expect(msg.data.length, 600);
    });

    test('byte-stream reassembly survives arbitrary slicing', () {
      final packet = GmPlugin.send(7, List.generate(1500, (i) => i & 0xFF)).toPacket(9);
      final wire = packet.toBytes();
      final packets = <GmPacket>[];
      final errors = <GmDecodeException>[];
      final r = GmFrameReassembler(
        onPacket: packets.add,
        onError: errors.add,
      );
      // Feed 1, 2, 3, ... byte slices, plus some junk before the first frame
      // (three resynchronisation errors, one per junk byte).
      r.feedStream([0x00, 0x13, 0x37]);
      var i = 0;
      var n = 1;
      while (i < wire.length) {
        final end = (i + n).clamp(0, wire.length);
        r.feedStream(wire.sublist(i, end));
        i = end;
        n = n % 7 + 1;
      }
      expect(errors, hasLength(3));
      expect(packets.length, 1);
      expect(packets.first.eventId, 9);
      expect(packets.first.body, packet.body);
    });

    test('smaller BLE write limit produces more, shorter frames', () {
      final packet = GmPlugin.send(2, List.filled(100, 0x42)).toPacket(1);
      final frames = packet.toFrames(frameCeiling: 20);
      expect(frames.every((f) => f.length <= 20), isTrue);
      expect(frames.length, (packet.body.length / 11).ceil());
      expect(decodeFrames(frames).body, packet.body);
    });

    test('a new first frame replaces an incomplete message', () {
      final big = GmPlugin.send(1, List.filled(600, 0x41)).toPacket(1).toFrames();
      final small = GmSystem.heartbeat().toPacket(2).toBytes();
      final packets = <GmPacket>[];
      final r = GmFrameReassembler(onPacket: packets.add);
      r.feedFrame(big[0]);
      r.feedFrame(small);
      expect(packets.length, 1);
      expect(packets.first.eventId, 2);
    });

    test('bad checksum and out-of-order heads are rejected', () {
      final errors = <String>[];
      final r = GmFrameReassembler(
        onPacket: (_) => fail('must not decode'),
        onError: (e) => errors.add(e.message),
      );
      final corrupt = hex(wireVectors['Brightness 5']!.$2);
      corrupt[11] = 6; // change the value, keep the old checksum
      r.feedFrame(corrupt);
      final frames = GmPlugin.send(1, List.filled(600, 0x41)).toPacket(1).toFrames();
      r.feedFrame(frames[1]);
      expect(errors, hasLength(2));
      expect(errors[0], contains('bad checksum'));
      expect(errors[1], contains('without a first frame'));
    });

    test('refuses payloads that would wrap the continuation head', () {
      final data = List.filled(GmPlugin.maxDataBytes, 0);
      final packet = GmPlugin.send(1, data).toPacket(1);
      expect(packet.toFrames(), hasLength(lessThan(240)));
      expect(() => packet.toFrames(frameCeiling: 20), throwsA(isA<GmEncodeException>()));
    });
  });

  group('replies', () {
    test('system STATUS success', () {
      final p = decodeFrames([hex('FA 00 00 0E 01 01 0E 06 00 00 01 00 01 1F')]);
      final r = GmReply(p, GmReplyKind.systemStatus);
      expect(r.isSuccess, isTrue);
      expect(r.statusNamespace, GmStatusNamespace.system);
    });

    test('plugin delivery ack with INT8 status and INT32 next_offset', () {
      final p = decodeFrames([
        hex('FA 00 00 16 01 0F 28 08 00 00 01 00 03 00 00 04 00 00 00 00 01 58')
      ]);
      final r = GmReply(p, GmReplyKind.pluginAck);
      expect(r.isSuccess, isTrue);
      expect(r.statusNamespace, GmStatusNamespace.plugin);
      expect(r.tlvs[1].asInt, 0);
    });

    test('non-zero status raises with the right namespace', () {
      final p = GmPacket(
        eventId: 1,
        serviceId: 1,
        commandId: 0x0E,
        tlvs: [Tlv.status(3), Tlv.string('brightness out of range')],
      );
      final r = GmReply(p, GmReplyKind.systemStatus);
      expect(r.status, GmSystemStatus.invalidParam);
      expect(r.message, 'brightness out of range');
      expect(r.ensureSuccess, throwsA(isA<GmStatusException>()));
    });

    test('device info STRING JSON', () {
      final p = GmPacket(
        eventId: 1,
        serviceId: 1,
        commandId: 2,
        tlvs: [Tlv.string('{"pver":2,"model":"GM-1","ver":"1.2.3","cap":5}')],
      );
      final info = GmDeviceInfo(GmReply(p, GmReplyKind.stringJson).json!);
      expect(info.model, 'GM-1');
      expect(info.firmwareVersion, '1.2.3');
      expect(info.capabilityMask, 5);
    });
  });

  group('frame status uplink', () {
    test('parses the 20-byte channel 0x0104 payload', () {
      final d = Uint8List.fromList([
        1, 5, // version, event type
        0, 0, 0, 7, // sequence
        0, 0, 0x10, 0, // timestamp
        0, 0, 0, 1, // frame id
        0xFF, 0xFF, // begin marker
        0, 0, // next expected
        0, 0, // status OK, not complete
      ]);
      final s = GmFrameStatus.tryParse(d)!;
      expect(s.isBegin, isTrue);
      expect(s.frameId, 1);
      expect(s.isOk, isTrue);
      expect(s.complete, isFalse);
    });
  });

  group('recording transport', () {
    test('legacy stream packets are split into Opus frames', () {
      final bursts = <GmOpusBurst>[];
      final events = <GmRecordingEvent>[];
      final p = GmRecordingStreamParser(onBurst: bursts.add, onEvent: events.add);

      // Format reply, start reply, then one packet with two legacy frames.
      final packet = <int>[0x52, 0x92, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0xFF];
      for (var f = 0; f < 2; f++) {
        final record = List<int>.filled(49, 0);
        record[4] = 40;
        for (var i = 0; i < 40; i++) {
          record[9 + i] = f * 100 + i;
        }
        packet.addAll(record);
      }
      final wire = [0x52, 0x13, 0x00, 0x31, 0x28, 0x00, 0x52, 0x11, 0x00, 1, 2, 3, ...packet];
      // Feed in two uneven slices.
      p.feed(wire.sublist(0, 30));
      p.feed(wire.sublist(30));

      expect(events.length, 2);
      expect(events[0].mode, 0);
      expect(events[1].isStart, isTrue);
      expect(events[1].timestamp, 0x010203);
      expect(bursts.length, 1);
      expect(bursts.first.frames.length, 2);
      expect(bursts.first.frames[1][0], 100);
      expect(bursts.first.frames[1].length, 40);
    });
  });
}
