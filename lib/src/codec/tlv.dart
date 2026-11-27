// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'dart:convert';
import 'dart:typed_data';

import 'errors.dart';

/// TLV type identifiers used by the GM business protocol.
///
/// Every TLV is `type:u8 length:u24be value[length]`. Multi-byte integers are
/// unsigned big-endian.
enum TlvType {
  bytes(0x01),
  string(0x02),
  int32(0x03),
  json(0x05),
  status(0x06),
  int16(0x07),
  int8(0x08);

  const TlvType(this.id);

  final int id;

  static TlvType? fromId(int id) {
    for (final t in TlvType.values) {
      if (t.id == id) return t;
    }
    return null;
  }
}

/// One decoded or to-be-encoded TLV.
class Tlv {
  Tlv(this.type, Uint8List value) : value = Uint8List.fromList(value);

  Tlv.bytes(List<int> data) : this(TlvType.bytes, Uint8List.fromList(data));

  Tlv.string(String text) : this(TlvType.string, _utf8(text));

  /// JSON TLV. The value is emitted with `jsonEncode`, i.e. without spaces,
  /// which matches the firmware vectors byte for byte.
  Tlv.json(Object? value) : this(TlvType.json, _utf8(jsonEncode(value)));

  Tlv.int8(int v) : this(TlvType.int8, _u(v, 1, 0xFF));

  Tlv.int16(int v) : this(TlvType.int16, _u(v, 2, 0xFFFF));

  Tlv.int32(int v) : this(TlvType.int32, _u(v, 4, 0xFFFFFFFF));

  Tlv.status(int v) : this(TlvType.status, _u(v, 1, 0xFF));

  final TlvType type;
  final Uint8List value;

  int get encodedLength => 4 + value.length;

  /// The value as an unsigned big-endian integer (INT8/INT16/INT32/STATUS).
  int get asInt {
    var out = 0;
    for (final b in value) {
      out = (out << 8) | b;
    }
    return out;
  }

  /// The value decoded as UTF-8. A trailing NUL is tolerated on receive.
  String get asString {
    var end = value.length;
    if (end > 0 && value[end - 1] == 0) end--;
    return utf8.decode(value.sublist(0, end), allowMalformed: true);
  }

  /// The value parsed as JSON (works for JSON TLVs and STRING TLVs that carry
  /// JSON, which the device-info and device-status replies do).
  dynamic get asJson => jsonDecode(asString);

  void writeTo(BytesBuilder out) {
    out.addByte(type.id);
    final n = value.length;
    if (n > 0xFFFFFF) throw GmEncodeException('TLV value too large: $n');
    out.addByte((n >> 16) & 0xFF);
    out.addByte((n >> 8) & 0xFF);
    out.addByte(n & 0xFF);
    out.add(value);
  }

  /// Encodes a list of TLVs into one contiguous byte string.
  static Uint8List encodeAll(Iterable<Tlv> tlvs) {
    final out = BytesBuilder(copy: false);
    for (final t in tlvs) {
      t.writeTo(out);
    }
    return out.toBytes();
  }

  /// Parses a complete, reassembled TLV stream.
  ///
  /// Unknown type IDs are rejected, and a truncated length is a hard error:
  /// the caller must reassemble every physical frame first, because a TLV
  /// header or value may straddle frames.
  static List<Tlv> parseAll(Uint8List data) {
    final out = <Tlv>[];
    var i = 0;
    while (i < data.length) {
      if (data.length - i < 4) {
        throw GmDecodeException('truncated TLV header at offset $i');
      }
      final type = TlvType.fromId(data[i]);
      if (type == null) {
        throw GmDecodeException(
            'unknown TLV type 0x${data[i].toRadixString(16)} at offset $i');
      }
      final n = (data[i + 1] << 16) | (data[i + 2] << 8) | data[i + 3];
      i += 4;
      if (i + n > data.length) {
        throw GmDecodeException('TLV length $n exceeds remaining bytes');
      }
      out.add(Tlv(type, Uint8List.sublistView(data, i, i + n)));
      i += n;
    }
    return out;
  }

  @override
  String toString() {
    switch (type) {
      case TlvType.string:
      case TlvType.json:
        return '${type.name}("$asString")';
      case TlvType.int8:
      case TlvType.int16:
      case TlvType.int32:
      case TlvType.status:
        return '${type.name}($asInt)';
      case TlvType.bytes:
        return 'bytes[${value.length}]';
    }
  }

  static Uint8List _utf8(String s) => Uint8List.fromList(utf8.encode(s));

  static Uint8List _u(int v, int width, int max) {
    if (v < 0 || v > max) {
      throw GmEncodeException('value $v out of range for $width-byte field');
    }
    final out = Uint8List(width);
    for (var i = width - 1; i >= 0; i--) {
      out[i] = v & 0xFF;
      v >>= 8;
    }
    return out;
  }
}
