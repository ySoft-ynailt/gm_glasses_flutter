// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import '../codec/errors.dart';
import '../codec/tlv.dart';
import 'request.dart';

/// Recording pickup modes for [GmSystem.recordingProcessing].
enum GmPickupMode {
  /// Fixed forward pickup (legacy default).
  frontFixed(0),

  /// Adaptive three-microphone meeting pickup.
  meeting(1),

  /// Focus on non-wearer speech, suppress the wearer.
  others(2),

  /// Balanced forward pickup retaining wearer and forward speech.
  frontBalanced(3),

  /// Focus on the forward target, suppress side speech.
  frontFocus(4);

  const GmPickupMode(this.value);
  final int value;
}

/// Native media operations for [GmSystem.media].
enum GmMediaOp {
  play(0),
  pause(1),
  volumeUp(2),
  volumeDown(3),
  mute(4),
  setVolume(5);

  const GmMediaOp(this.value);
  final int value;
}

/// Service `0x01`: heartbeat, device queries, display settings, audio
/// processing, media control and screenshot capture.
abstract final class GmSystem {
  static const int _svc = GmService.system;

  /// `01/01`. Expect STATUS 0. Useful as a link probe.
  static GmRequest heartbeat() =>
      const GmRequest(serviceId: _svc, commandId: 0x01, label: 'heartbeat');

  /// `01/02`. Replies with a STRING TLV that contains JSON with `pver`,
  /// `cap`, `model`, `sn`, `mac`, `name`, `ver`, `cver`, `hver`, `fver`.
  static GmRequest deviceInfo() => const GmRequest(
        serviceId: _svc,
        commandId: 0x02,
        reply: GmReplyKind.stringJson,
        label: 'deviceInfo',
      );

  /// `01/06`. Replies with STRING JSON: `bat`, `charging`, `pos`, `dist`,
  /// `angle`, `brt`, `autobrt`, `lang`, `font`, ... Unknown fields must be
  /// ignored.
  static GmRequest deviceStatus() => const GmRequest(
        serviceId: _svc,
        commandId: 0x06,
        reply: GmReplyKind.stringJson,
        label: 'deviceStatus',
      );

  /// `01/09`. Media fullscreen on/off.
  static GmRequest mediaFullscreen(bool enabled) =>
      _int8(0x09, enabled ? 1 : 0, 'mediaFullscreen');

  /// `01/0A`. HUD vertical position, 0–8. Applied asynchronously on the
  /// display task: query [deviceStatus] afterwards to confirm.
  static GmRequest screenHeight(int level) =>
      _int8(0x0A, _range(level, 0, 8, 'screenHeight'), 'screenHeight');

  /// `01/0B`. Optical distance, 0–8.
  static GmRequest opticalDistance(int level) =>
      _int8(0x0B, _range(level, 0, 8, 'opticalDistance'), 'opticalDistance');

  /// `01/0C`. Head-up angle; the valid range is product specific.
  static GmRequest headUpAngle(int value) =>
      _int8(0x0C, _range(value, 0, 255, 'headUpAngle'), 'headUpAngle');

  /// `01/0E`. Brightness 0–10. The handler rejects values above 10.
  static GmRequest brightness(int level) =>
      _int8(0x0E, _range(level, 0, 10, 'brightness'), 'brightness');

  /// `01/0F`. Automatic brightness. Nonzero means enabled; do not use the
  /// old "1 off / 2 on" convention.
  static GmRequest autoBrightness(bool enabled) =>
      _int8(0x0F, enabled ? 1 : 0, 'autoBrightness');

  /// `01/2F`. Selects noise reduction and pickup mode for the *next*
  /// recording. Omit [pickup] for firmware that predates pickup modes.
  static GmRequest recordingProcessing({
    required bool noiseReduction,
    GmPickupMode? pickup,
  }) =>
      GmRequest(
        serviceId: _svc,
        commandId: 0x2F,
        tlvs: [
          Tlv.int8(noiseReduction ? 0 : 1),
          if (pickup != null) Tlv.int8(pickup.value),
        ],
        label: 'recordingProcessing',
      );

  /// `01/65`. Requests a screenshot. Upload packets arrive as `01/66` and
  /// may start before this acknowledgement is consumed.
  static GmRequest screenshotRequest() => const GmRequest(
        serviceId: _svc,
        commandId: 0x65,
        reply: GmReplyKind.fireAndForget,
        label: 'screenshotRequest',
      );

  /// `01/6A`. Requests missing screenshot chunks (at most 64 per request).
  static GmRequest screenshotResend(List<int> missing) => GmRequest(
        serviceId: _svc,
        commandId: 0x6A,
        tlvs: [Tlv.json({'missing': missing})],
        label: 'screenshotResend',
      );

  /// `01/71`. AI voice reply preference on/off.
  static GmRequest aiVoiceReply(bool enabled) =>
      _int8(0x71, enabled ? 1 : 0, 'aiVoiceReply');

  /// `01/76`. Native media control. [volume] (0–100) is only used with
  /// [GmMediaOp.setVolume]. Confirms command handling only; it does not
  /// establish HFP or force an audio route.
  static GmRequest media(GmMediaOp op, {int? volume}) {
    if (op == GmMediaOp.setVolume && volume == null) {
      throw GmEncodeException('setVolume requires a volume');
    }
    return GmRequest(
      serviceId: _svc,
      commandId: 0x76,
      tlvs: [
        Tlv.int8(op.value),
        if (op == GmMediaOp.setVolume)
          Tlv.int8(_range(volume!, 0, 100, 'volume')),
      ],
      label: 'media.${op.name}',
    );
  }

  static GmRequest _int8(int cmd, int v, String label) => GmRequest(
        serviceId: _svc,
        commandId: cmd,
        tlvs: [Tlv.int8(v)],
        label: label,
      );

  static int _range(int v, int min, int max, String name) {
    if (v < min || v > max) {
      throw GmEncodeException('$name must be $min..$max, got $v');
    }
    return v;
  }
}

/// Typed view over the `deviceInfo` JSON document.
class GmDeviceInfo {
  GmDeviceInfo(this.raw);

  final Map<String, dynamic> raw;

  int? get protocolVersion => raw['pver'] as int?;
  int? get capabilityMask => raw['cap'] as int?;
  String? get model => raw['model'] as String?;
  String? get serialNumber => raw['sn'] as String?;
  String? get mac => raw['mac'] as String?;
  String? get name => raw['name'] as String?;
  String? get firmwareVersion => raw['ver'] as String?;
  String? get hardwareVersion => raw['hver'] as String?;
  String? get fontVersion => raw['fver'] as String?;

  @override
  String toString() => 'GmDeviceInfo($raw)';
}

/// Typed view over the `deviceStatus` JSON document.
class GmDeviceStatus {
  GmDeviceStatus(this.raw);

  final Map<String, dynamic> raw;

  int? get battery => raw['bat'] as int?;
  bool? get charging => _bool(raw['charging']);
  int? get position => raw['pos'] as int?;
  int? get distance => raw['dist'] as int?;
  int? get angle => raw['angle'] as int?;
  int? get brightness => raw['brt'] as int?;
  bool? get autoBrightness => _bool(raw['autobrt']);
  bool? get doNotDisturb => _bool(raw['dnd']);
  bool? get wearDetection => _bool(raw['wear_det']);

  static bool? _bool(dynamic v) {
    if (v == null) return null;
    if (v is bool) return v;
    if (v is num) return v != 0;
    return null;
  }

  @override
  String toString() => 'GmDeviceStatus($raw)';
}
