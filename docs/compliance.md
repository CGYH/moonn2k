# Standards reference and scope

Applies to moonn2k 0.2.0. This document explains which public references the
protocol definitions are based on, what the project claims, and what it
explicitly does not claim.

## 1. Target standard and public baselines

### 1.1 Target standard generation

moonn2k targets **NMEA 2000 Version 3.000 (with amendments)**. NMEA's
standards page lists this release; the standard is organised around the Main
Document, Appendix A&B (PGN definitions) and Appendix C / the Certification
Tool.

Official page: <https://www.nmea.org/nmea-2000.html>.

Naming the target generation does **not** mean this project holds the full
standard text, has completed clause-by-clause official conformance testing, or
has obtained NMEA product certification.

### 1.2 Field-definition baseline

Field names, bit offsets and lengths, signedness, resolutions, units, lookup
tables and the per-field `UnknownValue` / `OutOfRangeValue` / `ReservedValue`
sentinels are fixed to:

```text
canboat/canboat@6ce848c6048ae81414c90dd3cee57699f98c6738
file: docs/canboat.json
canboat SchemaVersion: 2.8.0
SHA-256: 3f5dc2c725ebcd7bb953ace431f9a7c057481762d72a509e27e91d3008d6d2bb
```

The project re-implements the field codecs in MoonBit from this data; it
does not copy or translate CANboat's `analyzer` or `common` source code. See
`THIRD_PARTY.md` for licensing/source notes and `docs/pgn-support.md` for the
per-field tables. Independent hand-built vectors are in
`fixtures/pgn20-vectors.json` and `fixtures/pgn-vectors.json`.

Public message descriptions and explicit limits were also checked against the
[NMEA 2000 PGN Web Report 3.002](https://web.nmea.org/External/WCPages/WCWebContent/webcontentpage.aspx?ContentID=189) (86-page PDF, SHA-256
`246310fcb8a0041a924233ae112c5ced05e8c0c232c88872fa809cb032b1b100`), for
example: 59904 is 3 bytes with no padding (p.1); 126464 is the PGN list (p.6);
126996 is Product Information (p.12); 127245/127257 (p.14–15); 129025
Position, Rapid Update (p.35). The report is not redistributed here.

Three different things must not be conflated:

- **NMEA 2000 Version 3.000** is the target protocol generation.
- **canboat SchemaVersion 2.8.0** is the version of the public field database.
- **Web Report 3.002** is the version of the public PGN report PDF.

## 2. Scope endpoint

The project's engineering endpoint is **complete, reproducible offline
coverage of the following 20 PGNs and the documented replay rules**. It is a
closed, enumerated subset — not the whole NMEA 2000 standard.

| # | PGN | Name |
|---:|---:|---|
| 1 | 59392 | ISO Acknowledgement |
| 2 | 59904 | ISO Request |
| 3 | 60928 | ISO Address Claim |
| 4 | 126464 | PGN List (Transmit and Receive) |
| 5 | 126992 | System Time |
| 6 | 126993 | Heartbeat |
| 7 | 126996 | Product Information |
| 8 | 127245 | Rudder |
| 9 | 127250 | Vessel Heading |
| 10 | 127251 | Rate of Turn |
| 11 | 127257 | Attitude |
| 12 | 127258 | Magnetic Variation |
| 13 | 128259 | Speed |
| 14 | 128267 | Water Depth |
| 15 | 129025 | Position, Rapid Update |
| 16 | 129026 | COG & SOG, Rapid Update |
| 17 | 129033 | Time & Date |
| 18 | 129283 | Cross Track Error |
| 19 | 129539 | GNSS DOPs |
| 20 | 130306 | Wind Data |

Capabilities covered by the subset endpoint:

| Area | Covered behaviour | Main evidence |
|---|---|---|
| 29-bit CAN ID | parse/construct priority, reserved, data page, PF, PS, source; PDU1/PDU2 split and PGN derivation | `src/identifier`, `fixtures/identifier.json` |
| Classic CAN frame | hard 0..8 byte bound; canonical hex input/output; structured length/hex errors | `src/frame` |
| Bit codecs | LSB-first, 1..64-bit windows, unaligned and signed reads/writes, bounds errors | `src/bits` |
| Fixed layouts | exact-length check for the 19 fixed layouts; unknown PGN passthrough; declared sentinels | `src/registry`, `src/pgn` |
| Variable list | 126464 `1+3n` (`0 <= n <= 74`), tail/code/oversize errors, short Fast Packet routing | `src/pgn/pgn20_test.mbt` |
| Fast Packet | 9..223 bytes for ordinary PGNs (126464: 1..223 after reassembly); 6/7-byte chunks; sequence ids 0..7; at most 32 frames | `src/fast_packet`, `fixtures/fast_packet.json` |
| Reassembly | out-of-order staging, idempotent duplicates, conflicts, restart, timeout, resource caps, tombstones | `src/fast_packet`, `src/replay` |
| Replay | candump-style parsing, 64-bit microsecond time, per-interface isolation, per-frame evidence lines, timeout vs EOF | `src/replay`, `fixtures/replay/` |
| Diagnostics | device summary for 60928/126996/126464; declared vs observed PGNs; directed 59904→126996 window correlation | `src/replay`, `fixtures/replay/` |

Each declared PGN is tested for a normal reference payload, boundaries,
declared sentinels, wrong-length rejection, encode/decode round-trip and a
hand-built fixed-byte reference. Project policies (exact-length layout,
1000 ms reassembly timeout, 2000 ms request window, 0xFF final-frame padding,
resource caps, replay handling of unknown PGNs) are engineering choices, not
claims about mandated standard constants.

## 3. Not claimed / out of scope

- Official clause-by-clause conformance to the full NMEA 2000 Version 3.000
  text and NMEA product certification. The project does not hold the official
  standard text, has not built a clause map, and does not use the official
  Certification Tool.
- Hardware, electrical, connector or real-time bus behaviour; hardware
  driving; Web UI.
- Complete J1939 transport (TP.BAM/TP.CM), online address-management state
  machines, full-CANboat analyzer compatibility, or proprietary PGN guesses.
- Repeating field groups other than the 126464 PGN list.
- Performance comparison with other implementations.

## 4. Worked synthetic examples

All payloads below are synthetic, hand-built vectors, not captured vessel
data and not official NMEA certification inputs.

### 4.1 Request, negative acknowledgement and product information

```text
(0.000000) can0 18EA2496#14F001
(0.010000) can0 18E89624#01FFFFFFFF14F001
```

Line 1: PGN 59904 from source 150 to destination 36 requesting PGN 126996
(`14 F0 01`, little-endian). Line 2: PGN 59392 from source 36 to destination
150; Control=1 (NAK), Group Function=255 (declared UnknownValue), 24 reserved
bits, target PGN 126996.

Replay output: `message` records for 59904 and 59392; the request record has
`requester=150`, `responder=36`, `target_pgn=126996`, `status="negative_ack"`,
`control=1`, `control_name="NAK"`, `reply_lines=[2]`, citing both lines.
Changing line 2 to interface `can1` breaks the interface match; changing the
control byte to 0 yields `ack_only` once the 2000 ms window is full (ACK is
never product data).

### 4.2 PGN list (126464), short and long

```text
(0.000000) can0 19EE9624#400A0014F00101F8
(0.005000) can0 19EE9624#410112F101FFFFFF
```

Session sequence id 2, declared length 10. The reassembled payload is
`0014F00101F80112F101`: Function Code 0 (Transmit PGN list) followed by
`[126996, 129025, 127250]`. The helper reproduces it with:

```bash
moon run cmd/n2k --target native -- decode --pgn 126464 \
  --hex 0014F00101F80112F101 --json
```

Changing the first payload byte to `01` yields a Receive PGN list. A single
frame `19EE9624#40040014F001FFFF` declares 4 bytes: payload `00 14 F0 01`,
function code 0 with the one entry `[126996]`. A payload length that is not
`1 + 3n` (one or two trailing bytes) is rejected with `InvalidPgnList`.

### 4.3 23-line mixed log and missing-fragment variant

`fixtures/replay/demo-23.log` is a synthetic 23-line log. Expected: three
delivered messages, 59904 (line 1), 129025 (line 3) and 126996 (line 23). The
134-byte Product Information is assembled from 20 distinct frames; its
evidence lines are `[2, 5..23]` (position line 3 and duplicate line 4 do not
contribute). Line 4 is reported as `IgnoredDuplicate`. The request on line 1
is `matched` to the complete product delivered at line 23 (`product_line=23`),
model `moonn2k-demo`, serial `SN00042`.

`fixtures/replay/missing-5.log` drops the frame counter 5 (original line 8)
while keeping timestamps. At EOF the clock is still 110 ms: only 59904 and
129025 are delivered; `IncompleteAtEof` reports `expected_frames=20`, 19
received counters and `missing_frames=[5]`; the request is
`observation_insufficient`. EOF does not advance time. Library-level tests
also cover advancing to 1109 ms (not expired), 1110 ms (one `SessionTimeout`
with missing `[5]`) and 2000 ms (request `no_reply`).

### 4.4 Eight new single-frame PGNs

| PGN | CAN ID and data | Key expected output |
|---:|---|---|
| 127245 | `09F10D24#00F9E803F401FFFF` | Instance 0, Direction Order 1, Angle Order 0.1 rad, Position 0.05 rad |
| 127251 | `09F11324#01001EFBFFFFFFFF` | SID 1, Rate raw -320000, -0.01 rad/s |
| 127257 | `0DF11924#01E8030CFEFA00FF` | SID 1, Yaw 0.1, Pitch -0.05, Roll 0.025 rad |
| 127258 | `1DF11A24#01F0204E0CFEFFFF` | Source Manual, Age of service 20000 d, Variation -0.05 rad |
| 128259 | `09F50324#015E01900100F0FF` | Water 3.5 m/s, Ground 4.0 m/s, Paddle wheel, direction 0 |
| 129033 | `0DF80924#204E10270000C4FF` | Date 20000, Time 1.0 s, Local Offset raw -60 = -3600 s |
| 129283 | `0DF90324#01302EFBFFFFFFFF` | Mode Autonomous, Navigation Terminated No, XTE raw -1234 = -12.34 m |
| 129539 | `19FA0324#01D34B007D003200` | Desired Auto, Actual 3D, HDOP 0.75, VDOP 1.25, TDOP 0.50 |

For 127257 changing Pitch bytes to `FF 7F` (0x7FFF, the declared
UnknownValue) yields `NotAvailable` for Pitch while Yaw and Roll keep their
values. 129025 `-100987654` is rendered as raw `-100987654` and
`-10.0987654` degrees. Reference value 3 for 127250/129026 is the declared
UnknownValue and decodes to `NotAvailable`, never `Simulator`. 130306
Reference 3 and 4 are `True (boat referenced)` and `True (water referenced)`.

### 4.5 Reproduction commands

```bash
moon run cmd/n2k --target native -- replay --file fixtures/replay/demo-23.log --json
moon run cmd/n2k --target native -- replay --file fixtures/replay/missing-5.log --json
moon run cmd/n2k --target native -- decode-frame --id 0x18EA2496 --data 14F001 --json
moon run cmd/n2k --target native -- decode-frame --id 0x18E89624 --data 01FFFFFFFF14F001 --json
moon run cmd/n2k --target native -- decode --pgn 126464 --hex 0014F00101F80112F101 --json
```

## 5. Evidence index

| Subject | Repository material |
|---|---|
| Target standard generation | Section 1.1; NMEA standards page |
| Field data version and licence | `THIRD_PARTY.md`, `docs/pgn-support.md` |
| 20-PGN scope and exclusions | Section 2–3, `docs/protocol-scope.md` |
| Fixed vectors | `fixtures/pgn20-vectors.json`, `fixtures/pgn-vectors.json`, `fixtures/identifier.json`, `fixtures/fast_packet.json` |
| Replay fixtures and independent expectations | `fixtures/replay/README.md`, `fixtures/replay/expected.json` |
| Tests and verification matrix | `docs/testing.md`, `docs/acceptance.md`, CI workflow |
| No certification claim | Section 1.1 and 3, README |
