// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import '../codec/errors.dart';
import '../codec/tlv.dart';
import 'request.dart';

/// Service `0x03`: native simultaneous / conversation translation UI.
///
/// Result arrays are **translation first, source second**. Microphone bytes
/// travel on the recording transport, not on these messages.
abstract final class GmTranslation {
  static const int _svc = GmService.translation;

  static GmRequest start(String title) => GmRequest(
        serviceId: _svc,
        commandId: 0x01,
        tlvs: [Tlv.string(title)],
        label: 'translation.start',
      );

  static GmRequest stop() => const GmRequest(
      serviceId: _svc, commandId: 0x02, label: 'translation.stop');

  static GmRequest provisional(String translated, String source) =>
      _result(0x03, translated, source, 'translation.provisional');

  static GmRequest finalResult(String translated, String source) =>
      _result(0x04, translated, source, 'translation.final');

  static GmRequest conversationStart(String title) => GmRequest(
        serviceId: _svc,
        commandId: 0x05,
        tlvs: [Tlv.string(title)],
        label: 'translation.conversationStart',
      );

  /// [background] true keeps the session in the background instead of exiting.
  static GmRequest conversationStop({bool background = false}) => GmRequest(
        serviceId: _svc,
        commandId: 0x06,
        tlvs: [Tlv.int8(background ? 1 : 0)],
        label: 'translation.conversationStop',
      );

  static GmRequest conversationProvisional(String translated, String source) =>
      _result(0x07, translated, source, 'translation.conversationProvisional');

  static GmRequest conversationFinal(String translated, String source) =>
      _result(0x08, translated, source, 'translation.conversationFinal');

  static GmRequest pause() =>
      const GmRequest(serviceId: _svc, commandId: 0x09, label: 'translation.pause');

  static GmRequest resume() => const GmRequest(
      serviceId: _svc, commandId: 0x0A, label: 'translation.resume');

  /// Recording source: glasses or phone microphone; front or omni pickup.
  /// The phone source requires omni.
  static GmRequest recordingSource({
    required bool phoneMic,
    required bool omni,
  }) {
    if (phoneMic && !omni) {
      throw GmEncodeException('phone microphone requires omni direction');
    }
    return GmRequest(
      serviceId: _svc,
      commandId: 0x0C,
      tlvs: [Tlv.int8(phoneMic ? 1 : 0), Tlv.int8(omni ? 1 : 0)],
      label: 'translation.recordingSource',
    );
  }

  /// Glasses → phone event `0x16`: the wearer asked to pause (0) or resume (1).
  static const int localPauseResumeEvent = 0x16;

  static GmRequest _result(int cmd, String t, String s, String label) =>
      GmRequest(
        serviceId: _svc,
        commandId: cmd,
        tlvs: [Tlv.json([t, s])],
        label: label,
      );
}

enum GmTeleprompterMode { manual(1), auto(2), aiFollow(3);
  const GmTeleprompterMode(this.value);
  final int value;
}

enum GmTeleprompterFontSize { small(1), large(2);
  const GmTeleprompterFontSize(this.value);
  final int value;
}

enum GmTeleprompterLineWidth { narrow(1), medium(2), wide(3);
  const GmTeleprompterLineWidth(this.value);
  final int value;
}

/// `displayMode` for [GmTeleprompter.displayUpdate].
enum GmTeleprompterDisplayMode { initial(1), up(2), down(3), fromMiddle(4);
  const GmTeleprompterDisplayMode(this.value);
  final int value;
}

/// `contentMode` for [GmTeleprompter.text].
enum GmTeleprompterContentMode { initial(1), prepend(2), append(3);
  const GmTeleprompterContentMode(this.value);
  final int value;
}

/// Service `0x04`: native teleprompter.
abstract final class GmTeleprompter {
  static const int _svc = GmService.teleprompter;

  /// Positional JSON `[width,height,cachePages,mode,fontSize,lineWidth,scene]`.
  /// [preview] selects scene 0 (preview) instead of 1 (actual).
  static GmRequest start({
    required int width,
    required int height,
    int cachePages = 3,
    GmTeleprompterMode mode = GmTeleprompterMode.manual,
    GmTeleprompterFontSize fontSize = GmTeleprompterFontSize.small,
    GmTeleprompterLineWidth lineWidth = GmTeleprompterLineWidth.medium,
    bool preview = false,
  }) =>
      GmRequest(
        serviceId: _svc,
        commandId: 0x01,
        tlvs: [
          Tlv.json([
            width,
            height,
            cachePages,
            mode.value,
            fontSize.value,
            lineWidth.value,
            preview ? 0 : 1,
          ]),
        ],
        label: 'teleprompter.start',
      );

  static GmRequest stop() => const GmRequest(
      serviceId: _svc, commandId: 0x02, label: 'teleprompter.stop');

  /// Glasses → phone `0x03`: integer 1 = previous/up, 2 = next/down.
  static const int pageRequestEvent = 0x03;

  static GmRequest displayUpdate({
    required GmTeleprompterDisplayMode mode,
    required int percentage,
    required int highlightStart,
    required int highlightEnd,
  }) {
    if (percentage < 0 || percentage > 100) {
      throw GmEncodeException('percentage must be 0..100');
    }
    return GmRequest(
      serviceId: _svc,
      commandId: 0x04,
      tlvs: [
        Tlv.int8(mode.value),
        Tlv.int8(percentage),
        Tlv.json([highlightStart, highlightEnd]),
      ],
      label: 'teleprompter.displayUpdate',
    );
  }

  /// Text content as a JSON array of strings. Highlight indexes refer to the
  /// renderer's text indexing, not GM byte offsets.
  static GmRequest text(
    List<String> lines, {
    GmTeleprompterContentMode mode = GmTeleprompterContentMode.initial,
  }) =>
      GmRequest(
        serviceId: _svc,
        commandId: 0x05,
        tlvs: [Tlv.int8(mode.value), Tlv.json(lines)],
        label: 'teleprompter.text',
      );

  static GmRequest highlight(int start, int end) => GmRequest(
        serviceId: _svc,
        commandId: 0x06,
        tlvs: [Tlv.json([start, end])],
        label: 'teleprompter.highlight',
      );

  static GmRequest mode(GmTeleprompterMode m) =>
      _int8(0x07, m.value, 'teleprompter.mode');

  static GmRequest fontSize(GmTeleprompterFontSize s) =>
      _int8(0x08, s.value, 'teleprompter.fontSize');

  static GmRequest lineWidth(GmTeleprompterLineWidth w) =>
      _int8(0x09, w.value, 'teleprompter.lineWidth');

  static GmRequest pause() => const GmRequest(
      serviceId: _svc, commandId: 0x0A, label: 'teleprompter.pause');

  static GmRequest resume() => const GmRequest(
      serviceId: _svc, commandId: 0x0B, label: 'teleprompter.resume');

  static GmRequest _int8(int cmd, int v, String label) => GmRequest(
      serviceId: _svc, commandId: cmd, tlvs: [Tlv.int8(v)], label: label);
}

enum GmNotificationStyle { detailed(1), compact(2);
  const GmNotificationStyle(this.value);
  final int value;
}

enum GmNotificationType { app(0), simulated(1), schedule(2);
  const GmNotificationType(this.value);
  final int value;
}

/// Service `0x05`: native notification cards.
abstract final class GmNotification {
  static const int _svc = GmService.notification;

  /// Pushes a notification. [timestamp] follows the App-local convention
  /// (wall-clock seconds adjusted by the zone offset), not UTC milliseconds.
  static GmRequest push({
    required int id,
    required String appName,
    required String title,
    required String content,
    required int timestamp,
    String packageName = '',
    GmNotificationType type = GmNotificationType.app,
    GmNotificationStyle style = GmNotificationStyle.detailed,
  }) =>
      GmRequest(
        serviceId: _svc,
        commandId: 0x01,
        tlvs: [
          Tlv.int8(style.value),
          // Key order matters for byte-identical output with the reference.
          Tlv.json({
            'id': id,
            'a': appName,
            'type': type.value,
            'ts': timestamp,
            'c': content,
            'ti': title,
            'pkg_name': packageName,
          }),
        ],
        label: 'notification.push',
      );

  /// Enables or disables the notification feature.
  static GmRequest setEnabled(bool enabled) => GmRequest(
        serviceId: _svc,
        commandId: 0x03,
        tlvs: [Tlv.int8(enabled ? 1 : 0)],
        label: 'notification.setEnabled',
      );

  /// Scroll speed 0–2.
  static GmRequest scrollSpeed(int speed) {
    if (speed < 0 || speed > 2) throw GmEncodeException('speed must be 0..2');
    return GmRequest(
      serviceId: _svc,
      commandId: 0x04,
      tlvs: [Tlv.int8(speed)],
      label: 'notification.scrollSpeed',
    );
  }
}

/// Service `0x10`: BLE accessory (ring/remote) gateway. The JSON schemas are
/// documented in `BLE_ACCESSORY_PROTOCOL.md`; these helpers only wrap them.
abstract final class GmHogp {
  static const int _svc = GmService.hogp;

  /// Command `0x01`: control operations such as `query_cap`, `query_status`,
  /// `scan_start`, `connect`, `disconnect`, `unbond`.
  static GmRequest control(Map<String, Object?> op) => GmRequest(
        serviceId: _svc,
        commandId: 0x01,
        tlvs: [Tlv.json(op)],
        label: 'hogp.control(${op['op']})',
      );

  /// Command `0x03`: GATT read/write/subscribe requests.
  static GmRequest gatt(Map<String, Object?> op) => GmRequest(
        serviceId: _svc,
        commandId: 0x03,
        tlvs: [Tlv.json(op)],
        label: 'hogp.gatt(${op['op']})',
      );

  /// Command `0x0B`: input-map configuration.
  static GmRequest inputMap(Map<String, Object?> map) => GmRequest(
        serviceId: _svc,
        commandId: 0x0B,
        tlvs: [Tlv.json(map)],
        label: 'hogp.inputMap',
      );

  static const int scanResultEvent = 0x02;
  static const int gattResultEvent = 0x04;
  static const int hidEvent = 0x06;
  static const int linkEvent = 0x07;
}
