## 0.1.0 — 2026-09-21

- Initial release, written against Plugin Open Platform public docs of 2026-09-21.
- GM framing, additive checksum, fragmentation and reassembly (whole-frame and byte-stream).
- Typed builders: system (`0x01`), translation (`0x03`), teleprompter (`0x04`),
  notifications (`0x05`), plugin messaging and Web Bridge scene (`0x0F`), HOGP (`0x10`).
- Recording-transport control bytes and legacy/compact Opus stream parser.
- `GmClient` with event-ID correlation, timeouts, flow-control handling and uplink stream.
- `flutter_blue_plus` transport and FlutterFlow custom actions.
- 56 golden vectors from `WIRE_EXAMPLES.md` covered by tests (81 tests).
- First pub.dev release: homepage, repository, topics; `flutterflow/` kept on GitHub only.
