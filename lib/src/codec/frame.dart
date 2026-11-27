// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:math' as math;
import 'dart:typed_data';

import 'errors.dart';
import 'tlv.dart';

/// Head byte of the first physical frame of every logical packet.
const int gmFirstFrameHead = 0xFA;

/// Bytes of envelope per physical frame: head(1) + length(3) + event(1) +
/// service(1) + command(1) + checksum(2).
const int gmEnvelopeBytes = 9;

/// Physical frame ceiling used by SPP/firmware and the reference clients.
const int gmDefaultFrameCeiling = 512;

/// Logical packet ceiling used by the reference client (80 KiB).
const int gmMaxLogicalLength = 80 * 1024;

/// Continuation heads wrap after this value. The App serializer wraps after
/// 0xEF and the firmware macro after 0xF0; we refuse to encode a message that
/// would reach either boundary.
const int gmMaxPhysicalFrames = 239;

/// A logical GM packet: one event/service/command plus its TLV stream.
class GmPacket {
  GmPacket({
    required this.eventId,
    required this.serviceId,
    required this.commandId,
    List<Tlv> tlvs = const [],
  }) : body = Tlv.encodeAll(tlvs);

  GmPacket.raw({
    required this.eventId,
    required this.serviceId,
    required this.commandId,
    required Uint8List body,
  }) : body = Uint8List.fromList(body);

  final int eventId;
  final int serviceId;
  final int commandId;

  /// The reassembled TLV bytes (everything between the 7-byte header and the
  /// checksum, across all physical frames).
  final Uint8List body;

  /// Logical length as advertised in every physical frame header.
  int get logicalLength => body.length + gmEnvelopeBytes;

  /// Lazily parsed TLVs. Throws [GmDecodeException] on a malformed stream.
  List<Tlv> get tlvs => _tlvs ??= Tlv.parseAll(body);
  List<Tlv>? _tlvs;

  /// Splits this packet into physical frames no longer than [frameCeiling]
  /// bytes. Each frame repeats the 7-byte header and carries its own checksum.
  List<Uint8List> toFrames({int frameCeiling = gmDefaultFrameCeiling}) {
    if (frameCeiling <= gmEnvelopeBytes) {
      throw GmEncodeException('frame ceiling must exceed $gmEnvelopeBytes');
    }
    if (logicalLength > gmMaxLogicalLength) {
      throw GmEncodeException(
          'logical length $logicalLength exceeds $gmMaxLogicalLength');
    }
    _checkByte(eventId, 'eventId');
    _checkByte(serviceId, 'serviceId');
    _checkByte(commandId, 'commandId');

    final chunk = frameCeiling - gmEnvelopeBytes;
    final frames = <Uint8List>[];
    var offset = 0;
    var head = gmFirstFrameHead;
    do {
      final n = math.min(body.length - offset, chunk);
      final frame = Uint8List(gmEnvelopeBytes + n);
      frame[0] = head;
      frame[1] = (logicalLength >> 16) & 0xFF;
      frame[2] = (logicalLength >> 8) & 0xFF;
      frame[3] = logicalLength & 0xFF;
      frame[4] = eventId;
      frame[5] = serviceId;
      frame[6] = commandId;
      frame.setRange(7, 7 + n, body, offset);
      final sum = gmChecksum(frame, 0, 7 + n);
      frame[7 + n] = sum >> 8;
      frame[8 + n] = sum & 0xFF;
      frames.add(frame);
      offset += n;
      head = frames.length; // 0x01, 0x02, ... for continuation frames
      if (frames.length > gmMaxPhysicalFrames && offset < body.length) {
        throw GmEncodeException(
            'message needs more than $gmMaxPhysicalFrames physical frames; '
            'reduce the payload instead of relying on head wrap-around');
      }
    } while (offset < body.length);
    return frames;
  }

  /// Convenience for single-frame commands: the whole wire image.
  Uint8List toBytes({int frameCeiling = gmDefaultFrameCeiling}) {
    final out = BytesBuilder(copy: false);
    for (final f in toFrames(frameCeiling: frameCeiling)) {
      out.add(f);
    }
    return out.toBytes();
  }

  @override
  String toString() {
    final svc = serviceId.toRadixString(16).padLeft(2, '0');
    final cmd = commandId.toRadixString(16).padLeft(2, '0');
    String tl;
    try {
      tl = tlvs.join(', ');
    } on GmDecodeException {
      tl = 'body[${body.length}]';
    }
    return 'GmPacket(ev=$eventId svc=0x$svc cmd=0x$cmd $tl)';
  }

  static void _checkByte(int v, String name) {
    if (v < 0 || v > 0xFF) throw GmEncodeException('$name out of range: $v');
  }
}

/// Additive checksum: sum of `data[start..end)` modulo 65536.
int gmChecksum(Uint8List data, int start, int end) {
  var sum = 0;
  for (var i = start; i < end; i++) {
    sum += data[i];
  }
  return sum & 0xFFFF;
}

/// Reassembles physical GM frames into logical [GmPacket]s.
///
/// Two feeding modes are supported:
///
/// * [feedFrame] for transports that deliver whole frames (a BLE notification
///   carries one complete physical frame);
/// * [feedStream] for byte streams (SPP/iAP2) where the physical frame length
///   must be derived from the logical length and the sender's frame ceiling.
///
/// A new `0xFA` frame always replaces an incomplete message, as the firmware
/// parser does. Malformed input is reported through [onError] and the parser
/// resynchronises on the next `0xFA`.
class GmFrameReassembler {
  GmFrameReassembler({
    required this.onPacket,
    this.onError,
    this.frameCeiling = gmDefaultFrameCeiling,
  });

  final void Function(GmPacket packet) onPacket;
  final void Function(GmDecodeException error)? onError;

  /// Ceiling used by the *sender* for byte-stream reassembly.
  final int frameCeiling;

  // Reassembly context.
  int? _logicalLength;
  int _eventId = 0, _serviceId = 0, _commandId = 0;
  int _nextHead = gmFirstFrameHead;
  final BytesBuilder _body = BytesBuilder(copy: false);

  // Stream buffer.
  final BytesBuilder _pending = BytesBuilder(copy: true);

  bool get hasPartialMessage => _logicalLength != null;

  /// Drops any partial state, e.g. after a connection reset.
  void reset() {
    _logicalLength = null;
    _nextHead = gmFirstFrameHead;
    _body.clear();
    _pending.clear();
  }

  /// Feeds exactly one complete physical frame.
  void feedFrame(Uint8List frame) {
    try {
      _consumeFrame(frame);
    } on GmDecodeException catch (e) {
      _abortMessage();
      onError?.call(e);
    }
  }

  /// Feeds an arbitrary slice of a byte stream.
  void feedStream(List<int> bytes) {
    _pending.add(bytes);
    final buf = _pending.toBytes();
    var consumed = 0;
    while (consumed < buf.length) {
      final rest = buf.length - consumed;
      if (rest < gmEnvelopeBytes) break;
      final head = buf[consumed];
      final expectFirst = _logicalLength == null;
      if (head != gmFirstFrameHead && (expectFirst || head != _nextHead)) {
        // Resynchronise on the next first-frame marker.
        _abortMessage();
        onError?.call(GmDecodeException(
            'unexpected head 0x${head.toRadixString(16)}; resynchronising'));
        consumed++;
        continue;
      }
      final logical =
          (buf[consumed + 1] << 16) | (buf[consumed + 2] << 8) | buf[consumed + 3];
      final remaining = head == gmFirstFrameHead
          ? logical - gmEnvelopeBytes
          : _logicalLength! - gmEnvelopeBytes - _body.length;
      if (remaining < 0) {
        _abortMessage();
        onError?.call(GmDecodeException('impossible logical length $logical'));
        consumed++;
        continue;
      }
      final bodyLen = math.min(remaining, frameCeiling - gmEnvelopeBytes);
      final frameLen = gmEnvelopeBytes + bodyLen;
      if (rest < frameLen) break;
      final frame = Uint8List.sublistView(buf, consumed, consumed + frameLen);
      try {
        _consumeFrame(frame);
        consumed += frameLen;
      } on GmDecodeException catch (e) {
        _abortMessage();
        onError?.call(e);
        consumed++;
      }
    }
    final leftover = buf.sublist(consumed);
    _pending.clear();
    _pending.add(leftover);
  }

  void _abortMessage() {
    _logicalLength = null;
    _nextHead = gmFirstFrameHead;
    _body.clear();
  }

  void _consumeFrame(Uint8List frame) {
    if (frame.length < gmEnvelopeBytes) {
      throw GmDecodeException('frame shorter than $gmEnvelopeBytes bytes');
    }
    final n = frame.length;
    final expected = (frame[n - 2] << 8) | frame[n - 1];
    final actual = gmChecksum(frame, 0, n - 2);
    if (expected != actual) {
      throw GmDecodeException(
          'bad checksum: expected 0x${expected.toRadixString(16)}, '
          'computed 0x${actual.toRadixString(16)}');
    }
    final head = frame[0];
    final logical = (frame[1] << 16) | (frame[2] << 8) | frame[3];
    if (logical < gmEnvelopeBytes) {
      throw GmDecodeException('impossible logical length $logical');
    }
    if (head == gmFirstFrameHead) {
      // A fresh first frame silently replaces any incomplete message.
      _abortMessage();
      _logicalLength = logical;
      _eventId = frame[4];
      _serviceId = frame[5];
      _commandId = frame[6];
    } else {
      if (_logicalLength == null) {
        throw GmDecodeException('continuation frame without a first frame');
      }
      if (head != _nextHead) {
        throw GmDecodeException(
            'out-of-order continuation head 0x${head.toRadixString(16)}');
      }
      if (logical != _logicalLength ||
          frame[4] != _eventId ||
          frame[5] != _serviceId ||
          frame[6] != _commandId) {
        throw GmDecodeException('continuation header does not match message');
      }
    }
    final bodyBytes = n - gmEnvelopeBytes;
    final remaining = _logicalLength! - gmEnvelopeBytes - _body.length;
    if (bodyBytes > remaining) {
      throw GmDecodeException(
          'frame body $bodyBytes exceeds remaining $remaining bytes');
    }
    _body.add(Uint8List.sublistView(frame, 7, 7 + bodyBytes));
    _nextHead = _nextHead == gmFirstFrameHead ? 1 : _nextHead + 1;
    if (_nextHead > 0xEF) _nextHead = 1;

    if (_body.length == _logicalLength! - gmEnvelopeBytes) {
      final packet = GmPacket.raw(
        eventId: _eventId,
        serviceId: _serviceId,
        commandId: _commandId,
        body: _body.toBytes(),
      );
      _abortMessage();
      onPacket(packet);
    }
  }
}
