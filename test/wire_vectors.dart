// Copyright (c) 2026 Ycommy. Licensed under the MIT License.
//
// Synthetic encoding vectors transcribed from the public MemoMind
// GlassSDK/docs/WIRE_EXAMPLES.md (2026-09-21). Event ID is 1 everywhere.

/// Title -> (description, hex bytes).
const Map<String, (String, String)> wireVectors = {
  'Heartbeat': (
    'Expect a STATUS response. No plugin required.',
    'FA 00 00 09 01 01 01 01 06',
  ),
  'Device information': (
    'Expect STRING JSON, not a JSON-type TLV.',
    'FA 00 00 09 01 01 02 01 07',
  ),
  'Device status': (
    'Expect STRING JSON. Ignore unknown fields.',
    'FA 00 00 09 01 01 06 01 0B',
  ),
  'Brightness 5': (
    'Brightness level 5; expect STATUS.',
    'FA 00 00 0E 01 01 0E 08 00 00 01 05 01 26',
  ),
  'Automatic brightness on': (
    '0 off / 1 on; expect STATUS.',
    'FA 00 00 0E 01 01 0F 08 00 00 01 01 01 23',
  ),
  'HUD vertical position 4': (
    'Display position level 4, not a pixel coordinate.',
    'FA 00 00 0E 01 01 0A 08 00 00 01 04 01 21',
  ),
  'HUD optical distance 4': (
    'Optical distance level 4; expect STATUS.',
    'FA 00 00 0E 01 01 0B 08 00 00 01 04 01 22',
  ),
  'Audio ENC and forward pickup': (
    'Send on GM command link before raw recording start.',
    'FA 00 00 13 01 01 2F 08 00 00 01 00 08 00 00 01 00 01 50',
  ),
  'Audio raw processing': (
    'ENC off; pickup omitted for compatibility.',
    'FA 00 00 0E 01 01 2F 08 00 00 01 01 01 43',
  ),
  'Media play': (
    'Native media control; does not carry audio or establish HFP.',
    'FA 00 00 0E 01 01 76 08 00 00 01 00 01 89',
  ),
  'Media pause': (
    'Pause operation is 1 in the handler enum.',
    'FA 00 00 0E 01 01 76 08 00 00 01 01 01 8A',
  ),
  'Media volume 50 percent': (
    'Operation 5 followed by volume 50 decimal.',
    'FA 00 00 13 01 01 76 08 00 00 01 05 08 00 00 01 32 01 CE',
  ),
  'Translation start': (
    'Open a native translation session; expect STATUS.',
    'FA 00 00 11 01 03 01 02 00 00 04 44 65 6D 6F 02 9B',
  ),
  'Translation final text': (
    'Within an active native translation session: translated text first, source second.',
    'FA 00 00 1B 01 03 04 05 00 00 0E 5B 22 48 65 6C 6C 6F 22 2C 22 48 69 22 5D 05 41',
  ),
  'Translation stop': (
    'Close the native translation session.',
    'FA 00 00 09 01 03 02 01 09',
  ),
  'Teleprompter start': (
    'Example product geometry; manual mode, small text, medium line width, preview scene.',
    'FA 00 00 20 01 04 01 05 00 00 13 5B 36 30 30 2C 33 35 30 2C 33 2C 31 2C 31 2C 32 2C 30 5D 05 1D',
  ),
  'Teleprompter text': (
    'Initial text content in an active teleprompter session.',
    'FA 00 00 1B 01 04 05 08 00 00 01 01 05 00 00 09 5B 22 48 65 6C 6C 6F 22 5D 04 27',
  ),
  'Teleprompter highlight': (
    'Text indexes, not GM byte offsets; validate indexing with the renderer.',
    'FA 00 00 12 01 04 06 05 00 00 05 5B 30 2C 35 5D 02 6A',
  ),
  'Teleprompter stop': (
    'Stop native teleprompter session.',
    'FA 00 00 09 01 04 02 01 0A',
  ),
  'Notification': (
    'Detailed notification with synthetic timestamp; replace with the documented App-local seconds convention.',
    'FA 00 00 65 01 05 01 08 00 00 01 01 05 00 00 53 7B 22 69 64 22 3A 31 2C 22 61 22 3A 22 44 65 6D 6F 22 2C 22 74 79 70 65 22 3A 30 2C 22 74 73 22 3A 30 2C 22 63 22 3A 22 48 65 6C 6C 6F 22 2C 22 74 69 22 3A 22 53 44 4B 22 2C 22 70 6B 67 5F 6E 61 6D 65 22 3A 22 65 78 61 6D 70 6C 65 2E 73 64 6B 22 7D 19 EB',
  ),
  'Screenshot request': (
    'Receive asynchronous command 66 upload markers/chunks; see PROTOCOL.md screenshot contract.',
    'FA 00 00 09 01 01 65 01 6A',
  ),
  'Web Bridge clear': (
    'Requires running Web Bridge. Clear payload contains a compatibility byte.',
    'FA 00 00 14 01 0F 28 07 00 00 02 00 01 01 00 00 01 00 01 52',
  ),
  'Web Bridge text Hi': (
    'Object 1; x=10, y=20, width=200, height=40, border/radius=0.',
    'FA 00 00 20 01 0F 28 07 00 00 02 00 02 01 00 00 0D 01 00 0A 00 14 00 C8 00 28 00 00 48 69 03 2B',
  ),
  'Web Bridge rectangle': (
    'Object 2; border=1, radius=0.',
    'FA 00 00 1E 01 0F 28 07 00 00 02 00 03 01 00 00 0B 02 00 0A 00 14 00 C8 00 28 01 00 02 79',
  ),
  'Web Bridge line': (
    'Object 3; from (0,0) to (100,50), stroke=1.',
    'FA 00 00 1D 01 0F 28 07 00 00 02 00 05 01 00 00 0A 03 00 00 00 00 00 64 00 32 01 02 02',
  ),
  'Web Bridge bitmap': (
    '2x2 GRAY_4 checkerboard, one byte per row.',
    'FA 00 00 1F 01 0F 28 07 00 00 02 00 06 01 00 00 0C 00 00 00 00 00 02 00 02 00 01 F0 0F 02 71',
  ),
  'Web Bridge delete object': (
    'Delete object 1.',
    'FA 00 00 14 01 0F 28 07 00 00 02 00 04 01 00 00 01 01 01 56',
  ),
  'Web Bridge LZ4 bitmap': (
    'Raw LZ4 block: token 20 means two literal bytes F0 0F; no match or frame header. Requires Host LZ4.',
    'FA 00 00 24 01 0F 28 07 00 00 02 00 07 01 00 00 11 00 00 00 00 00 02 00 02 00 01 00 00 00 02 20 F0 0F 02 9E',
  ),
  'Web Bridge frame begin': (
    'Frame ID 1, one tile. Wait for channel 0104 begin status before sending tile.',
    'FA 00 00 19 01 0F 28 07 00 00 02 00 08 01 00 00 06 00 00 00 01 00 01 01 65',
  ),
  'Web Bridge framed LZ4 tile': (
    'Frame ID 1, tile 0, final 2x2 tile. Wait for application frame status, not just delivery ACK.',
    'FA 00 00 2A 01 0F 28 07 00 00 02 00 09 01 00 00 17 00 00 00 01 00 00 00 00 00 00 00 02 00 02 00 01 00 00 00 02 20 F0 0F 02 AD',
  ),
  'HOGP capabilities': (
    'Response is JSON capability data; not an ordinary success STATUS.',
    'FA 00 00 1F 01 10 01 05 00 00 12 7B 22 6F 70 22 3A 22 71 75 65 72 79 5F 63 61 70 22 7D 07 A4',
  ),
  'HOGP status': (
    'Response is a JSON state snapshot.',
    'FA 00 00 22 01 10 01 05 00 00 15 7B 22 6F 70 22 3A 22 71 75 65 72 79 5F 73 74 61 74 75 73 22 7D 09 1A',
  ),
  'HOGP scan start': (
    'ACK first; scan lifecycle and batches arrive asynchronously.',
    'FA 00 00 42 01 10 01 05 00 00 35 7B 22 6F 70 22 3A 22 73 63 61 6E 5F 73 74 61 72 74 22 2C 22 72 65 70 6F 72 74 22 3A 74 72 75 65 2C 22 64 75 72 61 74 69 6F 6E 5F 6D 73 22 3A 31 30 30 30 30 7D 13 99',
  ),
  'HOGP scan stop': (
    'Wait for scan-ended event as well as ACK.',
    'FA 00 00 1F 01 10 01 05 00 00 12 7B 22 6F 70 22 3A 22 73 63 61 6E 5F 73 74 6F 70 22 7D 07 A5',
  ),
  'HOGP connect': (
    'Synthetic address only. Replace with address/type from the same scan.',
    'FA 00 00 46 01 10 01 05 00 00 39 7B 22 6F 70 22 3A 22 63 6F 6E 6E 65 63 74 22 2C 22 61 64 64 72 22 3A 22 41 41 3A 42 42 3A 43 43 3A 44 44 3A 45 45 3A 46 46 22 2C 22 61 64 64 72 5F 74 79 70 65 22 3A 30 7D 12 7E',
  ),
  'HOGP enable normalized HID events': (
    'Enable normalized forwarding only; matches the independent HOGP quick start. Returns JSON, not a STATUS success.',
    'FA 00 00 40 01 10 01 05 00 00 33 7B 22 6F 70 22 3A 22 65 6E 61 62 6C 65 5F 68 69 64 5F 65 76 65 6E 74 22 2C 22 65 6E 61 62 6C 65 22 3A 74 72 75 65 2C 22 72 61 77 22 3A 66 61 6C 73 65 7D 13 69',
  ),
  'HOGP enable HID events': (
    'Returns enable/raw/rate_hz JSON. Raw reports are a separate opt-in.',
    'FA 00 00 3F 01 10 01 05 00 00 32 7B 22 6F 70 22 3A 22 65 6E 61 62 6C 65 5F 68 69 64 5F 65 76 65 6E 74 22 2C 22 65 6E 61 62 6C 65 22 3A 74 72 75 65 2C 22 72 61 77 22 3A 74 72 75 65 7D 13 1C',
  ),
  'HOGP GATT list': (
    'Requires HID readiness; collect all list fragments from command 05.',
    'FA 00 00 25 01 10 01 05 00 00 18 7B 22 6F 70 22 3A 22 71 75 65 72 79 5F 67 61 74 74 5F 6C 69 73 74 22 7D 0A 47',
  ),
  'HOGP descriptor': (
    'Collect command 0A descriptor fragments.',
    'FA 00 00 3A 01 10 01 05 00 00 2D 7B 22 6F 70 22 3A 22 71 75 65 72 79 5F 68 69 64 5F 64 65 73 63 22 2C 22 69 6E 63 6C 75 64 65 5F 75 73 61 67 65 73 22 3A 74 72 75 65 7D 12 0E',
  ),
  'HOGP read': (
    'Example handles only. Await GM ACK and separate read_result with seq=12.',
    'FA 00 00 41 01 10 03 05 00 00 34 7B 22 73 65 71 22 3A 31 32 2C 22 6F 70 22 3A 22 72 65 61 64 22 2C 22 6C 69 73 74 5F 69 64 22 3A 31 2C 22 76 61 6C 75 65 5F 68 61 6E 64 6C 65 22 3A 33 37 7D 11 D2',
  ),
  'HOGP write': (
    'Two raw write bytes in BYTES TLV. Use current discovered handles and properties.',
    'FA 00 00 48 01 10 03 05 00 00 35 7B 22 73 65 71 22 3A 31 33 2C 22 6F 70 22 3A 22 77 72 69 74 65 22 2C 22 6C 69 73 74 5F 69 64 22 3A 31 2C 22 76 61 6C 75 65 5F 68 61 6E 64 6C 65 22 3A 33 37 7D 01 00 00 02 01 02 12 70',
  ),
  'HOGP subscribe': (
    'Glasses configure the accessory CCCD. This is not the phone-facing CCCD.',
    'FA 00 00 71 01 10 03 05 00 00 64 7B 22 73 65 71 22 3A 31 34 2C 22 6F 70 22 3A 22 73 75 62 73 63 72 69 62 65 22 2C 22 6C 69 73 74 5F 69 64 22 3A 31 2C 22 76 61 6C 75 65 5F 68 61 6E 64 6C 65 22 3A 33 37 2C 22 63 63 63 64 5F 68 61 6E 64 6C 65 22 3A 33 38 2C 22 73 75 62 73 63 72 69 62 65 5F 74 79 70 65 22 3A 22 6E 6F 74 69 66 79 22 7D 23 31',
  ),
  'HOGP unsubscribe': (
    'Await asynchronous unsubscribe_result.',
    'FA 00 00 59 01 10 03 05 00 00 4C 7B 22 73 65 71 22 3A 31 35 2C 22 6F 70 22 3A 22 75 6E 73 75 62 73 63 72 69 62 65 22 2C 22 6C 69 73 74 5F 69 64 22 3A 31 2C 22 76 61 6C 75 65 5F 68 61 6E 64 6C 65 22 3A 33 37 2C 22 63 63 63 64 5F 68 61 6E 64 6C 65 22 3A 33 38 7D 1A 7B',
  ),
  'HOGP input map': (
    'Example maps Consumer Play/Pause usage to logical PLAY_PAUSE. Replaces the whole map.',
    'FA 00 00 58 01 10 0B 05 00 00 4B 7B 22 76 65 72 73 69 6F 6E 22 3A 31 2C 22 72 75 6C 65 73 22 3A 5B 7B 22 74 79 70 65 22 3A 22 75 73 61 67 65 5F 6B 65 79 22 2C 22 70 61 67 65 22 3A 31 32 2C 22 75 73 61 67 65 22 3A 32 30 35 2C 22 6B 65 79 22 3A 31 30 7D 5D 7D 19 85',
  ),
  'HOGP disconnect': (
    'Queued disconnect; wait for link state.',
    'FA 00 00 20 01 10 01 05 00 00 13 7B 22 6F 70 22 3A 22 64 69 73 63 6F 6E 6E 65 63 74 22 7D 08 07',
  ),
  'HOGP unbond': (
    'Removes accessory bond; do not send merely to probe connectivity.',
    'FA 00 00 1C 01 10 01 05 00 00 0F 7B 22 6F 70 22 3A 22 75 6E 62 6F 6E 64 22 7D 06 5B',
  ),
  'HOGP read result': (
    'Synthetic glasses-to-phone success result. Correlate JSON seq=12, not this illustrative GM event ID.',
    'FA 00 00 5D 01 10 04 05 00 00 4A 7B 22 73 65 71 22 3A 31 32 2C 22 65 76 65 6E 74 22 3A 22 72 65 61 64 5F 72 65 73 75 6C 74 22 2C 22 6C 69 73 74 5F 69 64 22 3A 31 2C 22 76 61 6C 75 65 5F 68 61 6E 64 6C 65 22 3A 33 37 2C 22 61 74 74 5F 65 72 72 22 3A 30 7D 01 00 00 02 01 02 1A 17',
  ),
  'HOGP notification data': (
    'Synthetic unsolicited accessory value. Not a pending read response.',
    'FA 00 00 4A 01 10 04 05 00 00 38 7B 22 65 76 65 6E 74 22 3A 22 6E 6F 74 69 66 79 22 2C 22 73 65 71 22 3A 30 2C 22 6C 69 73 74 5F 69 64 22 3A 31 2C 22 76 61 6C 75 65 5F 68 61 6E 64 6C 65 22 3A 33 37 7D 01 00 00 01 01 13 F0',
  ),
  'HOGP control success': (
    'Synthetic response to control event 1: queue accepted, not scan/connect/disconnect completion. Do not send this as a request.',
    'FA 00 00 0E 01 10 01 06 00 00 01 00 01 21',
  ),
  'HOGP scan result': (
    'Synthetic glasses-to-controller notification. Copy adv_addr and adv_addr_type into connect addr and addr_type. Not a response correlated by GM event ID.',
    'FA 00 00 97 01 10 02 05 00 00 8A 7B 22 73 65 71 22 3A 30 2C 22 73 63 61 6E 5F 69 64 22 3A 31 2C 22 64 65 76 69 63 65 73 22 3A 5B 7B 22 61 64 76 5F 61 64 64 72 22 3A 22 41 41 3A 42 42 3A 43 43 3A 44 44 3A 45 45 3A 46 46 22 2C 22 61 64 76 5F 61 64 64 72 5F 74 79 70 65 22 3A 30 2C 22 72 73 73 69 22 3A 2D 34 38 2C 22 6E 61 6D 65 22 3A 22 44 65 6D 6F 20 48 49 44 22 2C 22 73 65 72 76 69 63 65 5F 75 75 69 64 73 22 3A 5B 22 31 38 31 32 22 5D 7D 5D 7D 2C 77',
  ),
  'HOGP link ready': (
    'Synthetic unsolicited HID-ready event. Numeric readiness flags; private GATT is not ready in this example.',
    'FA 00 00 8A 01 10 07 05 00 00 7D 7B 22 73 74 61 74 65 22 3A 32 2C 22 72 65 61 73 6F 6E 22 3A 31 2C 22 65 72 72 22 3A 30 2C 22 63 6F 6E 6E 65 63 74 65 64 22 3A 31 2C 22 62 6F 6E 64 65 64 22 3A 31 2C 22 68 69 64 5F 72 65 61 64 79 22 3A 31 2C 22 67 61 74 74 5F 72 65 61 64 79 22 3A 30 2C 22 61 64 64 72 22 3A 22 41 41 3A 42 42 3A 43 43 3A 44 44 3A 45 45 3A 46 46 22 2C 22 61 64 64 72 5F 74 79 70 65 22 3A 30 7D 28 2F',
  ),
  'HOGP link disconnected': (
    'Synthetic manual-disconnect event; bond retained. The address may be empty depending on state.',
    'FA 00 00 8A 01 10 07 05 00 00 7D 7B 22 73 74 61 74 65 22 3A 34 2C 22 72 65 61 73 6F 6E 22 3A 35 2C 22 65 72 72 22 3A 30 2C 22 63 6F 6E 6E 65 63 74 65 64 22 3A 30 2C 22 62 6F 6E 64 65 64 22 3A 31 2C 22 68 69 64 5F 72 65 61 64 79 22 3A 30 2C 22 67 61 74 74 5F 72 65 61 64 79 22 3A 30 2C 22 61 64 64 72 22 3A 22 41 41 3A 42 42 3A 43 43 3A 44 44 3A 45 45 3A 46 46 22 2C 22 61 64 64 72 5F 74 79 70 65 22 3A 30 7D 28 33',
  ),
  'HOGP normalized Up press': (
    'Synthetic normalized keyboard Up press; key and phase zero are valid. Firmware-generated event, not a command for injecting a key. Release uses phase 1; actual report ID and timestamp depend on the accessory/session.',
    'FA 00 00 99 01 10 06 05 00 00 8C 7B 22 74 79 70 65 22 3A 22 68 69 64 5F 6B 65 79 22 2C 22 6B 65 79 22 3A 30 2C 22 70 68 61 73 65 22 3A 30 2C 22 73 72 63 22 3A 31 2C 22 61 78 69 73 22 3A 30 2C 22 72 69 64 22 3A 31 2C 22 61 70 70 22 3A 36 35 35 34 32 2C 22 76 61 6C 22 3A 31 2C 22 6E 6F 72 6D 22 3A 31 2C 22 78 22 3A 30 2C 22 79 22 3A 30 2C 22 6D 6F 64 22 3A 30 2C 22 70 61 67 65 22 3A 37 2C 22 75 73 61 67 65 22 3A 38 32 2C 22 74 73 22 3A 31 30 30 30 7D 28 CC',
  ),
  'HOGP normalized Up release': (
    'Synthetic normalized keyboard Up release matching the press fixture. Do not treat it as a second navigation press or transmit it as a command.',
    'FA 00 00 99 01 10 06 05 00 00 8C 7B 22 74 79 70 65 22 3A 22 68 69 64 5F 6B 65 79 22 2C 22 6B 65 79 22 3A 30 2C 22 70 68 61 73 65 22 3A 31 2C 22 73 72 63 22 3A 31 2C 22 61 78 69 73 22 3A 30 2C 22 72 69 64 22 3A 31 2C 22 61 70 70 22 3A 36 35 35 34 32 2C 22 76 61 6C 22 3A 30 2C 22 6E 6F 72 6D 22 3A 30 2C 22 78 22 3A 30 2C 22 79 22 3A 30 2C 22 6D 6F 64 22 3A 30 2C 22 70 61 67 65 22 3A 37 2C 22 75 73 61 67 65 22 3A 38 32 2C 22 74 73 22 3A 31 31 30 30 7D 28 CC',
  ),
  'HOGP raw HID report': (
    'Synthetic two-byte report. Decode its bits using the actual accessory descriptor.',
    'FA 00 00 35 01 10 06 05 00 00 22 7B 22 74 79 70 65 22 3A 22 68 69 64 5F 72 61 77 22 2C 22 72 69 64 22 3A 31 2C 22 6C 65 6E 22 3A 32 7D 01 00 00 02 01 00 0C 00',
  ),
  'Response examples': (
    'For brightness event 1, STATUS success (14 bytes) is:',
    'FA 00 00 0E 01 01 0E 06 00 00 01 00 01 1F',
  ),
};
