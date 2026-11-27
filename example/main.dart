// Copyright (c) 2026 Ycommy. Licensed under the MIT License.
//
// Prints the wire image of a few commands and drives the client against an
// in-memory fake, so the package can be explored without glasses:
//
//   dart run example/main.dart

import 'dart:async';

import 'package:gm_glasses_ble/gm_glasses_ble.dart';

String hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');

Future<void> main() async {
  print('== Wire images (event ID 1) ==');
  for (final r in [
    GmSystem.heartbeat(),
    GmSystem.brightness(5),
    GmHud.text(id: 1, x: 10, y: 20, width: 200, height: 40, text: 'Hi'),
    GmNotification.push(
      id: 1,
      appName: 'Demo',
      title: 'SDK',
      content: 'Hello',
      timestamp: 0,
      packageName: 'example.sdk',
    ),
  ]) {
    print('${r.label.padRight(20)} ${hex(r.toPacket(1).toBytes())}');
  }

  print('\n== Fragmentation of a 600-byte scene message at MTU 23 ==');
  final frames = GmPlugin.send(1, List.filled(600, 0x41)).toPacket(1).toFrames(frameCeiling: 20);
  print('${frames.length} physical frames, first: ${hex(frames.first)}');

  print('\n== Request/response against a fake device ==');
  late GmLoopbackTransport t;
  final fake = GmFrameReassembler(onPacket: (req) {
    final reply = GmPacket(
      eventId: req.eventId,
      serviceId: req.serviceId,
      commandId: req.commandId,
      tlvs: req.commandId == 0x06
          ? [Tlv.string('{"bat":81,"charging":0,"brt":5,"pos":4}')]
          : [Tlv.status(0)],
    );
    scheduleMicrotask(() => t.injectIncoming(reply.toBytes()));
  });
  t = GmLoopbackTransport(onWrite: (b, _) => fake.feedFrame(b));
  final client = GmClient(t, log: print);
  await client.heartbeat();
  await client.setBrightness(7);
  final status = await client.deviceStatus();
  print('battery ${status.battery}% brightness ${status.brightness}');
  await client.close();
}
