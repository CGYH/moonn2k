# Replay fixtures (synthetic)

All files here are hand-built synthetic candump-style logs. They are **not**
NMEA certification vectors and contain no captured vessel data.

Format: `(seconds.microseconds) interface 8-hex-CAN-ID#data-hex`.
The replay CLI reads the files from disk; unit tests embed equivalent inputs
so the pure core never needs file I/O.

| File | Purpose | Independent expectation |
|---|---|---|
| `demo-23.log` | Synthetic 23-line mixed log (every line hand-built) | Delivers 59904 (line 1), 129025 (line 3), 126996 (line 23). Product evidence lines `[2,5..23]` (20 frames; line 3 position and line 4 duplicate are excluded). Line 4 is an `IgnoredDuplicate` of frame counter 1. Request line 1 matches the product delivered at 110 ms (`product_line=23`, reply lines exclude 3 and 4). Model `moonn2k-demo`, serial `SN00042`. |
| `missing-5.log` | Same 23-line log with original line 8 (counter 5, 35 ms) removed, timestamps kept | Delivers only 59904 and 129025. At EOF (110 ms) no timeout is applied; diagnostic `IncompleteAtEof` reports `expected_frames=20`, 19 received counters, `missing_frames=[5]`. Request status `observation_insufficient` because the 2000 ms window has not closed. Advance the replay clock to 1109 ms: still pending. 1110 ms: one `SessionTimeout` report with missing `[5]`. 2000 ms: request status `no_reply`. |
| `negative-ack.log` | Directed request, NAK from the responder, request for another PGN, broadcast request | Line 1 request matches line 2 `59392` control 1 from source 36 to destination 150: `negative_ack` / NAK. Other two requests are `not_eligible`. |
| `ack-only.log` | Directed request + control 0 ACK + late unrelated position frame so the 2000 ms window is full | Request status `ack_only`, control 0, no product line; ACK is never treated as model/serial data. |
| `ack-controls.log` | Request with control 0 and control 2 from the responder in one window | Explicit negative (control 2, Access Denied) wins over the bare ACK: status `negative_ack`, control 2. |
| `device-summary.log` | Address claim 60928, transmit list 126464 (10 bytes), receive list 126464 (4 bytes), full 134-byte product info from source 36 on can0 | Device source 36: one address claim, one product info, two PGN lists; declared transmit `[126996,129025,127250]`, declared receive `[126996]`; observed transmit includes `60928`, `126464`, `126996`; no incomplete session at EOF. |
| `malformed.log` | One example of each malformed class followed by a valid request | Nine format diagnostics with physical line numbers and codes (`StandardFrame`, `CanFd`, `RemoteFrame`, `ErrorFrame`, `OddNibbles`, `TooLongData`, `InvalidTime`, `InvalidDataHex`, `MalformedLine`), then line 10 still decodes as 59904. Exit code 3; JSON envelope keeps the processed record in `data` and sets `ok=false`. |
| `turn-demo.log` | Four single-frame navigation records (all source 36) in one time sequence: Rudder, Vessel Heading, Rate of Turn, Attitude | Line 1 (127245): Angle Order 0.1 rad, Position 0.05 rad. Line 2 (127250): Heading 0.4369 rad, Deviation +0.01, Variation -0.005, Reference Magnetic. Line 3 (127251): Rate raw -320000 -> -0.01 rad/s. Line 4 (127257): Yaw 0.1, Pitch -0.05, Roll 0.025 rad. Each value carries its physical line number. |

## Additional library-level cases (see `src/replay/replay_test.mbt`)

- 1999 / 2000 / 2001 ms product delivery against the left-closed,
  right-open 2000 ms request window.
- Wrong interface (`can1`), reversed source/destination, wrong target PGN.
- Product fragments predating the request (suspicious, never confirmed).
- Overlapping requests sharing one broadcast product (ambiguous, no consumption)
  and two product replies in one window.
- Conflicting product information plus negative acknowledgement.
- Fast Packet restart, conflicting duplicate frame, per-interface isolation,
  tombstone expiry not counted as loss, unknown PGN passthrough.
