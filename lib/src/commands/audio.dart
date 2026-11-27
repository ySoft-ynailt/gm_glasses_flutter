// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:typed_data';

/// Raw control messages for the *recording transport* (Classic SPP
/// `00002024-...`, iAP2 `ql.iap2.protocol01`, or the BLE recording
/// characteristic once the firmware ships it). These are **not** GM frames:
/// no header, no checksum.
///
/// Sequence: send [requestLegacyFormat] (or [requestCompactFormat]), wait up
/// to ~800 ms for a `52 13` reply, send [start], wait up to 3 s for `52 11`,
/// consume stream packets, send [stop], keep reading briefly for the tail.
abstract final class GmRecordingControl {
  static const int magic = 0x52;

  /// `52 12 00`: 49-byte legacy frame records.
  static final Uint8List requestLegacyFormat = Uint8List.fromList([0x52, 0x12, 0x00]);

  /// `52 12 01`: compact 40-byte Opus records.
  static final Uint8List requestCompactFormat = Uint8List.fromList([0x52, 0x12, 0x01]);

  /// `52 01 00`: start the firmware's default recording scene.
  static final Uint8List start = Uint8List.fromList([0x52, 0x01, 0x00]);

  /// `52 00 00`: stop. There is no acknowledgement.
  static final Uint8List stop = Uint8List.fromList([0x52, 0x00, 0x00]);

  static const int formatReply = 0x13;
  static const int startReply = 0x11;
}

/// One packet of the recording stream: a burst of 1–8 Opus frames
/// (16 kHz mono, 20 ms each).
class GmOpusBurst {
  GmOpusBurst(this.streamCommand, this.frames);

  /// `0x92` for the recording started by `52 01 00`; other values belong to
  /// other audio consumers and are dropped by [GmRecordingStreamParser].
  final int streamCommand;
  final List<Uint8List> frames;
}

/// Parsed control reply from the recording transport.
class GmRecordingEvent {
  GmRecordingEvent.formatNegotiated(this.mode)
      : noiseMode = null,
        timestamp = null;

  GmRecordingEvent.started(this.noiseMode, this.timestamp) : mode = null;

  /// Negotiated record format (0 legacy, 1 compact).
  final int? mode;
  final int? noiseMode;

  /// Low 24 bits of the recording timestamp.
  final int? timestamp;

  bool get isStart => noiseMode != null;
}

/// Byte-stream parser for the recording transport. Handles fragmented and
/// coalesced packets and resynchronises on `0x52`.
class GmRecordingStreamParser {
  GmRecordingStreamParser({
    required this.onBurst,
    this.onEvent,
    this.compact = false,
    this.recordingCommand = 0x92,
  });

  final void Function(GmOpusBurst burst) onBurst;
  final void Function(GmRecordingEvent event)? onEvent;

  /// True after negotiating compact mode (`52 13 01 ...`).
  bool compact;

  /// Stream command that belongs to our recording.
  final int recordingCommand;

  static const int _headerBytes = 12;
  static const int _legacyRecord = 49;
  static const int _compactRecord = 40;
  static const int _opusOffsetInLegacy = 9;

  final BytesBuilder _buf = BytesBuilder(copy: true);

  void reset() => _buf.clear();

  void feed(List<int> bytes) {
    _buf.add(bytes);
    var d = _buf.toBytes();
    var i = 0;
    while (i < d.length) {
      if (d[i] != GmRecordingControl.magic) {
        i++; // resynchronise
        continue;
      }
      if (d.length - i < 2) break;
      final cmd = d[i + 1];
      // Control replies.
      if (cmd == GmRecordingControl.formatReply) {
        if (d.length - i < 6) break;
        final mode = d[i + 2];
        compact = mode == 1;
        onEvent?.call(GmRecordingEvent.formatNegotiated(mode));
        i += 6;
        continue;
      }
      if (cmd == GmRecordingControl.startReply) {
        if (d.length - i < 6) break;
        final ts = (d[i + 3] << 16) | (d[i + 4] << 8) | d[i + 5];
        onEvent?.call(GmRecordingEvent.started(d[i + 2], ts));
        i += 6;
        continue;
      }
      if (cmd < 0x90 || cmd > 0x94) {
        i++;
        continue;
      }
      // Stream packet.
      if (d.length - i < _headerBytes) break;
      final frameCount = d[i + 6];
      if (frameCount < 1 || frameCount > 8 || d[i + 11] != 0xFF) {
        i++;
        continue;
      }
      final record = compact ? _compactRecord : _legacyRecord;
      final total = _headerBytes + frameCount * record;
      if (d.length - i < total) break;
      if (cmd == recordingCommand) {
        final frames = <Uint8List>[];
        var p = i + _headerBytes;
        for (var f = 0; f < frameCount; f++) {
          if (compact) {
            frames.add(Uint8List.sublistView(d, p, p + _compactRecord));
          } else {
            final len = d[p + 4];
            frames.add(Uint8List.sublistView(
                d, p + _opusOffsetInLegacy, p + _opusOffsetInLegacy + len));
          }
          p += record;
        }
        onBurst(GmOpusBurst(cmd, frames));
      }
      i += total;
    }
    final rest = d.sublist(i);
    _buf.clear();
    _buf.add(rest);
  }
}
