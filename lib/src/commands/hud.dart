// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:convert';
import 'dart:typed_data';

import '../codec/errors.dart';
import '../codec/tlv.dart';
import 'request.dart';

/// Application-message envelope, service `0x0F`.
///
/// `plugin.send` delivers `INT16 channel, BYTES data` to the glasses plugin
/// that is currently running (command `0x28`). The glasses acknowledge with
/// `INT8 status, INT32 next_offset`; a business reply, if any, arrives as an
/// unsolicited command `0x29` with the same channel/data layout.
abstract final class GmPlugin {
  static const int deliverCommand = 0x28;
  static const int uplinkCommand = 0x29;

  /// Largest application payload that fits the 80 KiB logical limit.
  static const int maxDataBytes = 81901;

  static GmRequest send(int channel, List<int> data) {
    if (channel < 0 || channel > 0xFFFF) {
      throw GmEncodeException('channel must be 0..65535');
    }
    if (data.isEmpty) {
      throw GmEncodeException('the runtime rejects empty application messages');
    }
    if (data.length > maxDataBytes) {
      throw GmEncodeException('application payload exceeds $maxDataBytes bytes');
    }
    return GmRequest(
      serviceId: GmService.plugin,
      commandId: deliverCommand,
      tlvs: [Tlv.int16(channel), Tlv.bytes(data)],
      reply: GmReplyKind.pluginAck,
      label: 'plugin.send(ch=$channel, ${data.length}B)',
    );
  }
}

/// An application message received from the running glasses plugin
/// (`0x0F/0x29`) or decoded from a delivery.
class GmPluginMessage {
  GmPluginMessage(this.channel, this.data);

  final int channel;
  final Uint8List data;

  static GmPluginMessage? tryParse(List<Tlv> tlvs) {
    if (tlvs.length < 2 ||
        tlvs[0].type != TlvType.int16 ||
        tlvs[1].type != TlvType.bytes) {
      return null;
    }
    return GmPluginMessage(tlvs[0].asInt, tlvs[1].value);
  }

  @override
  String toString() => 'GmPluginMessage(ch=$channel, ${data.length}B)';
}

/// Payload builders for the public Web Bridge scene renderer
/// (`GlassSDK/examples/web_bridge`), which must already be running on the
/// glasses. Channels 1–6 are LVGL objects and raw pixels; 7–9 are LZ4 tiles.
///
/// Every builder returns a [GmRequest] ready for `GmClient.send`.
abstract final class GmHud {
  static const int channelClear = 1;
  static const int channelText = 2;
  static const int channelRect = 3;
  static const int channelDelete = 4;
  static const int channelLine = 5;
  static const int channelBitmap = 6;
  static const int channelLz4Bitmap = 7;
  static const int channelFrameBegin = 8;
  static const int channelFrameTile = 9;

  /// Channel the renderer uses for frame-status uplinks (`0x0104`).
  static const int channelFrameStatus = 0x0104;

  /// The renderer keeps at most this many live text/rect/line objects.
  static const int maxObjects = 16;

  /// Clears every scene object. Carries one compatibility byte because the
  /// runtime rejects empty messages.
  static GmRequest clear() => GmPlugin.send(channelClear, const [0x00]);

  /// Text box. Text wraps inside the box; there is no font/colour/alignment
  /// selection. Reuse [id] to update an existing object.
  static GmRequest text({
    required int id,
    required int x,
    required int y,
    required int width,
    required int height,
    int border = 0,
    int radius = 0,
    required String text,
  }) {
    final bytes = utf8.encode(text);
    if (bytes.contains(0)) {
      throw GmEncodeException('text must not contain NUL bytes');
    }
    final b = BytesBuilder(copy: false)
      ..addByte(_u8(id, 'id'))
      ..add(_u16(x, 'x'))
      ..add(_u16(y, 'y'))
      ..add(_u16(width, 'width'))
      ..add(_u16(height, 'height'))
      ..addByte(_u8(border, 'border'))
      ..addByte(_u8(radius, 'radius'))
      ..add(bytes);
    return GmPlugin.send(channelText, b.toBytes());
  }

  /// Transparent rectangle with a white outline. Border 0 is normalised to 1.
  static GmRequest rectangle({
    required int id,
    required int x,
    required int y,
    required int width,
    required int height,
    int border = 1,
    int radius = 0,
  }) {
    final b = BytesBuilder(copy: false)
      ..addByte(_u8(id, 'id'))
      ..add(_u16(x, 'x'))
      ..add(_u16(y, 'y'))
      ..add(_u16(width, 'width'))
      ..add(_u16(height, 'height'))
      ..addByte(_u8(border, 'border'))
      ..addByte(_u8(radius, 'radius'));
    return GmPlugin.send(channelRect, b.toBytes());
  }

  /// Deletes one object by ID.
  static GmRequest delete(int id) =>
      GmPlugin.send(channelDelete, [_u8(id, 'id')]);

  /// Straight line. Stroke 0 is normalised to 1.
  static GmRequest line({
    required int id,
    required int x1,
    required int y1,
    required int x2,
    required int y2,
    int stroke = 1,
  }) {
    final b = BytesBuilder(copy: false)
      ..addByte(_u8(id, 'id'))
      ..add(_u16(x1, 'x1'))
      ..add(_u16(y1, 'y1'))
      ..add(_u16(x2, 'x2'))
      ..add(_u16(y2, 'y2'))
      ..addByte(_u8(stroke, 'stroke'));
    return GmPlugin.send(channelLine, b.toBytes());
  }

  /// Raw GRAY_4 bitmap: two pixels per byte, high nibble = left pixel,
  /// 0 black … 15 white. [pixels] must hold exactly `stride * height` bytes;
  /// [stride] defaults to `(width + 1) ~/ 2`.
  static GmRequest bitmap({
    required int x,
    required int y,
    required int width,
    required int height,
    required List<int> pixels,
    int? stride,
  }) {
    final s = stride ?? (width + 1) ~/ 2;
    if (width <= 0 || height <= 0) {
      throw GmEncodeException('bitmap needs nonzero width and height');
    }
    if (s < (width + 1) ~/ 2) {
      throw GmEncodeException('stride $s too small for width $width');
    }
    if (pixels.length != s * height) {
      throw GmEncodeException(
          'bitmap needs ${s * height} bytes, got ${pixels.length}');
    }
    final b = BytesBuilder(copy: false)
      ..add(_u16(x, 'x'))
      ..add(_u16(y, 'y'))
      ..add(_u16(width, 'width'))
      ..add(_u16(height, 'height'))
      ..add(_u16(s, 'stride'))
      ..add(pixels);
    return GmPlugin.send(channelBitmap, b.toBytes());
  }

  /// Unframed LZ4 tile (channel 7): presents immediately. [lz4Block] is a
  /// raw LZ4 block (no frame header) decoding to `stride * height` bytes
  /// where `stride == ceil(width / 2)`.
  static GmRequest lz4Bitmap({
    required int x,
    required int y,
    required int width,
    required int height,
    required List<int> lz4Block,
  }) {
    final stride = (width + 1) ~/ 2;
    final b = BytesBuilder(copy: false)
      ..add(_u16(x, 'x'))
      ..add(_u16(y, 'y'))
      ..add(_u16(width, 'width'))
      ..add(_u16(height, 'height'))
      ..add(_u16(stride, 'stride'))
      ..add(_u32(stride * height))
      ..add(lz4Block);
    return GmPlugin.send(channelLz4Bitmap, b.toBytes());
  }

  /// Begins an atomic multi-tile frame (channel 8). Wait for the channel
  /// `0x0104` status uplink before sending the first tile.
  static GmRequest frameBegin({required int frameId, required int tileCount}) {
    if (tileCount < 1 || tileCount > 256) {
      throw GmEncodeException('tileCount must be 1..256');
    }
    final b = BytesBuilder(copy: false)
      ..add(_u32(frameId))
      ..add(_u16(tileCount, 'tileCount'));
    return GmPlugin.send(channelFrameBegin, b.toBytes());
  }

  /// One tile of an atomic frame (channel 9). Send tiles in ascending
  /// [tileIndex] order and wait for the status uplink after each one; only
  /// the final tile presents the frame.
  static GmRequest frameTile({
    required int frameId,
    required int tileIndex,
    required int x,
    required int y,
    required int width,
    required int height,
    required List<int> lz4Block,
  }) {
    final stride = (width + 1) ~/ 2;
    final b = BytesBuilder(copy: false)
      ..add(_u32(frameId))
      ..add(_u16(tileIndex, 'tileIndex'))
      ..add(_u16(x, 'x'))
      ..add(_u16(y, 'y'))
      ..add(_u16(width, 'width'))
      ..add(_u16(height, 'height'))
      ..add(_u16(stride, 'stride'))
      ..add(_u32(stride * height))
      ..add(lz4Block);
    return GmPlugin.send(channelFrameTile, b.toBytes());
  }

  static int _u8(int v, String name) {
    if (v < 0 || v > 0xFF) throw GmEncodeException('$name must be 0..255');
    return v;
  }

  static List<int> _u16(int v, String name) {
    if (v < 0 || v > 0xFFFF) throw GmEncodeException('$name must be 0..65535');
    return [v >> 8, v & 0xFF];
  }

  static List<int> _u32(int v) =>
      [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
}

/// Decoded channel `0x0104` frame-status uplink from the Web Bridge renderer.
class GmFrameStatus {
  GmFrameStatus({
    required this.sequence,
    required this.timestampMs,
    required this.frameId,
    required this.tileIndex,
    required this.nextTileIndex,
    required this.status,
    required this.complete,
  });

  static const int beginMarker = 0xFFFF;

  final int sequence;
  final int timestampMs;
  final int frameId;

  /// Received tile index, or [beginMarker] for the begin acknowledgement.
  final int tileIndex;
  final int nextTileIndex;
  final int status;
  final bool complete;

  bool get isOk => status == 0;
  bool get isBegin => tileIndex == beginMarker;

  static const statusNames = {
    0: 'OK',
    1: 'invalid payload',
    2: 'missing LZ4',
    3: 'decode failure',
    4: 'allocation failure',
    5: 'framebuffer failure',
    6: 'wrong/inactive frame',
    7: 'wrong tile index',
    8: 'timeout',
  };

  static GmFrameStatus? tryParse(Uint8List d) {
    if (d.length != 20 || d[0] != 1 || d[1] != 5) return null;
    final v = ByteData.sublistView(d);
    return GmFrameStatus(
      sequence: v.getUint32(2),
      timestampMs: v.getUint32(6),
      frameId: v.getUint32(10),
      tileIndex: v.getUint16(14),
      nextTileIndex: v.getUint16(16),
      status: d[18],
      complete: d[19] == 1,
    );
  }

  @override
  String toString() =>
      'GmFrameStatus(frame=$frameId tile=${isBegin ? 'begin' : tileIndex} '
      'next=$nextTileIndex status=${statusNames[status] ?? status} '
      'complete=$complete)';
}
