// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import '../codec/errors.dart';
import '../codec/frame.dart';
import '../codec/tlv.dart';

/// GM service identifiers on the command transport.
abstract final class GmService {
  static const int system = 0x01;
  static const int translation = 0x03;
  static const int teleprompter = 0x04;
  static const int notification = 0x05;
  static const int navigation = 0x06;
  static const int plugin = 0x0F;
  static const int hogp = 0x10;
}

/// How the glasses answer a given request.
enum GmReplyKind {
  /// `STATUS status [, STRING message]` from the system status namespace.
  systemStatus,

  /// `INT8 status, INT32 next_offset` from the plugin result namespace.
  pluginAck,

  /// `STRING` whose text is a JSON document (device info / device status).
  stringJson,

  /// A command that produces data through other packets (e.g. screenshot
  /// upload) or whose acknowledgement should not be waited on.
  fireAndForget,
}

/// A request that still needs an event ID. Build one with the helpers in
/// `GmSystem`, `GmHud`, `GmTeleprompter`, ... and hand it to `GmClient`.
class GmRequest {
  const GmRequest({
    required this.serviceId,
    required this.commandId,
    this.tlvs = const [],
    this.reply = GmReplyKind.systemStatus,
    this.label = '',
  });

  final int serviceId;
  final int commandId;
  final List<Tlv> tlvs;
  final GmReplyKind reply;

  /// Human-readable name for logs.
  final String label;

  GmPacket toPacket(int eventId) => GmPacket(
        eventId: eventId,
        serviceId: serviceId,
        commandId: commandId,
        tlvs: tlvs,
      );

  @override
  String toString() =>
      'GmRequest($label svc=0x${serviceId.toRadixString(16)} '
      'cmd=0x${commandId.toRadixString(16)})';
}

/// The decoded answer to a [GmRequest].
class GmReply {
  GmReply(this.packet, this.kind);

  final GmPacket packet;
  final GmReplyKind kind;

  List<Tlv> get tlvs => packet.tlvs;

  /// Status value, in the namespace of [kind]. `0` always means success.
  ///
  /// The firmware can answer any command with a generic STATUS TLV when it
  /// fails before the handler runs, so the TLV *type* is inspected rather
  /// than the expected kind.
  int get status {
    if (tlvs.isEmpty) return 0;
    final first = tlvs.first;
    if (first.type == TlvType.status || first.type == TlvType.int8) {
      return first.asInt;
    }
    return 0;
  }

  GmStatusNamespace get statusNamespace =>
      tlvs.isNotEmpty && tlvs.first.type == TlvType.int8
          ? GmStatusNamespace.plugin
          : GmStatusNamespace.system;

  bool get isSuccess => status == 0;

  /// Optional human-readable message appended by system-service handlers.
  String? get message {
    for (final t in tlvs.skip(1)) {
      if (t.type == TlvType.string) return t.asString;
    }
    return null;
  }

  /// For [GmReplyKind.stringJson] replies: the parsed JSON document.
  Map<String, dynamic>? get json {
    for (final t in tlvs) {
      if (t.type == TlvType.string || t.type == TlvType.json) {
        final v = t.asJson;
        if (v is Map<String, dynamic>) return v;
      }
    }
    return null;
  }

  /// Throws [GmStatusException] unless [isSuccess].
  void ensureSuccess() {
    if (!isSuccess) {
      throw GmStatusException(status, statusNamespace, message);
    }
  }

  @override
  String toString() => 'GmReply($packet)';
}

/// System STATUS namespace, service `0x01` and other native services.
abstract final class GmSystemStatus {
  static const int ok = 0;
  static const int error = 1;
  static const int invalidCommand = 2;
  static const int invalidParam = 3;
  static const int outOfMemory = 4;
  static const int timeout = 5;
  static const int notSupported = 6;
  static const int busy = 7;
  static const int retry = 8;

  static String describe(int s) => const {
        0: 'OK',
        1: 'generic error',
        2: 'invalid command',
        3: 'invalid parameter',
        4: 'out of memory',
        5: 'timeout',
        6: 'not supported',
        7: 'busy',
        8: 'error; retry immediately',
      }[s] ??
      'unknown status $s';
}

/// Plugin INT8 result namespace (positive form of `GM_PLUGIN_E*`).
abstract final class GmPluginStatus {
  static const int ok = 0;
  static const int einval = 1;
  static const int enotsup = 2;
  static const int ebusy = 3;
  static const int enomem = 4;
  static const int eio = 5;
  static const int eperm = 6;
  static const int estate = 7;
  static const int eversion = 8;
  static const int efull = 9;

  static String describe(int s) => const {
        0: 'GM_PLUGIN_OK',
        1: 'GM_PLUGIN_EINVAL',
        2: 'GM_PLUGIN_ENOTSUP',
        3: 'GM_PLUGIN_EBUSY',
        4: 'GM_PLUGIN_ENOMEM',
        5: 'GM_PLUGIN_EIO',
        6: 'GM_PLUGIN_EPERM',
        7: 'GM_PLUGIN_ESTATE',
        8: 'GM_PLUGIN_EVERSION',
        9: 'GM_PLUGIN_EFULL',
      }[s] ??
      'unknown plugin status $s';
}
