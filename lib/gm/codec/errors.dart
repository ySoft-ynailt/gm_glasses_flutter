// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

/// Base class for every error raised by this package.
class GmException implements Exception {
  GmException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// A value cannot be encoded into a valid GM frame or TLV.
class GmEncodeException extends GmException {
  GmEncodeException(super.message);
}

/// Incoming bytes violate the GM framing or TLV rules.
class GmDecodeException extends GmException {
  GmDecodeException(super.message);
}

/// The glasses answered a request with a non-zero status.
class GmStatusException extends GmException {
  GmStatusException(this.status, this.namespace, [String? text])
      : super('${namespace.name} status $status${text == null ? '' : ': $text'}');

  final int status;
  final GmStatusNamespace namespace;
}

/// A request timed out or the transport went away while a request was pending.
class GmTransportException extends GmException {
  GmTransportException(super.message);
}

/// The GM protocol has two independent status tables. Do not apply one to the
/// other: a plugin INT8 result of 3 means EBUSY, a system STATUS of 3 means
/// INVALID_PARAM.
enum GmStatusNamespace { system, plugin }
