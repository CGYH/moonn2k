# Verification (0.2.0)

This page maps the 20-PGN and replay behaviour to automated tests and lists
how to reproduce the verification run. A 0.1.2 (10 PGNs) baseline is kept in
git history.

## Per-PGN verification

Rules: layouts, units, resolutions, lookups and sentinels are from
`canboat/canboat@6ce848c6` (`docs/canboat.json`, SchemaVersion 2.8.0); public
report references are noted in `docs/compliance.md`; project choices are
marked. Each row is exercised by tests in `src/pgn/pgn_test.mbt` /
`src/pgn/pgn20_test.mbt` or the replay tests.

| PGN | Layout (bytes) | Transport | Covered behaviour | Primary test |
|---:|---:|---|---|---|
| 59392 | 8 | single | ACK/NAK/Access Denied/Address Busy lookups, Group Function UnknownValue, reserved bits, round-trip, length 7 rejected | `PGN-59392 ISO Acknowledgement` |
| 59904 | 3 | single | requested PGN 126996, exact 3 bytes, reject 2 and 8 bytes, round-trip | `PGN-59904 ISO Request`; CLI strict length |
| 60928 | 8 | single | NAME fields, lookup sentinels, all-ones UnknownValue, min/max, round-trip | `PGN-60928 ISO Address Claim` |
| 126464 | 1+3n | Fast Packet | n=0,1,2,3,74,75; residual tails; unknown function code; short 1/4/7-byte Fast Packet; encode/decode | `PGN-126464 ...` (3 tests) |
| 126992 | 8 | single | date/time scaling, UnknownValue SID 255, Date/Time sentinels, round-trip | `PGN-126992 System Time` |
| 126993 | 8 | single | transmit offset, controller/equipment lookups, Equipment Status UnknownValue, round-trip | `PGN-126993 Heartbeat` |
| 126996 | 134 | Fast Packet | four text fields, version/product code, certification lookup, round-trip, length 100 rejected, 20-frame reassembly | `PGN-126996 Product Information`; `fast packet end-to-end` |
| 127245 | 8 | single | Direction Order lookup, signed angle/position, 0x7FFF NA, 0x7FFE OOR, 0x7FFD reserved, round-trip | `PGN-127245 Rudder` |
| 127250 | 8 | single | signed deviation/variation, Reference 1 Magnetic, Reference 3 Unknown -> NotAvailable | `PGN-127250 Vessel Heading`; reference-3 test |
| 127251 | 8 | single | signed raw -320000 -> -0.01 rad/s; raw 1 stays 1 and displays 0.00000003125; U/OOR sentinels | `PGN-127251 Rate of Turn`; CLI precision |
| 127257 | 8 | single | yaw/pitch/roll signed; Pitch 0x7FFF NA with other axes preserved | `PGN-127257 Attitude` |
| 127258 | 8 | single | Source lookup, Source OOR=14, date 20000 d, variation -0.05 rad, variation NA | `PGN-127258 Magnetic Variation` |
| 128259 | 8 | single | water/ground speed scaling, water reference lookup, direction raw, NA | `PGN-128259 Speed` |
| 128267 | 8 | single | 32-bit depth, signed offset, Range 10 m, NA, round-trip | `PGN-128267 Water Depth` |
| 129025 | 8 | single | signed 1e-7 lat/lon, -100987654 raw and -10.0987654 deg, NA, round-trip | `PGN-129025 Position Rapid`; CLI precision |
| 129026 | 8 | single | COG Reference lookup, Reference 3 Unknown -> NotAvailable, COG/SOG NA, round-trip | `PGN-129026 COG SOG Rapid`; reference-3 test |
| 129033 | 8 | single | date/time scaling, Local Offset -60 -> -3600 s, offset NA | `PGN-129033 Time & Date` |
| 129283 | 8 | single | XTE mode lookup, Navigation Terminated, signed XTE -1234 -> -12.34 m, mode 15 Unknown, NA | `PGN-129283 Cross Track Error` |
| 129539 | 8 | single | Desired 3 Auto, Actual 2 3D, signed HDOP/VDOP/TDOP, VDOP NA | `PGN-129539 GNSS DOPs` |
| 130306 | 8 | single | Reference 2 Apparent, 3 boat-referenced true, 4 water-referenced true, 7 Unknown, 5 unnamed lookup | `PGN-130306 Wind Data`; wind reference test |

## Replay, device and request correlation

| Requirement | Evidence | Status |
|---|---|---|
| Line format `(sec.usec) iface 8hexID#data`, LF/CRLF, case-insensitive hex, blank skip, physical line numbers | `parse_log_line`; `replay parser` tests; `malformed.log` | pass |
| Invalid time, backward time, standard frame, CAN FD, remote, error frame, odd nibble, too long, bad hex, malformed | `replay parser` + `backward time` + CLI format test; `malformed.log` (exit 3) | pass |
| Illegal records never join next message | malformed.log line 10 still decodes 59904 alone | pass |
| 64-bit elapsed time, sub-ms precision, long gaps, large absolute epoch | `ingest_us`, `expire_us`, `timeout depends only on elapsed microseconds since progress`, explicit advance test | pass |
| Evidence after timeout, destination isolation, restart, invalid staged chunks, completion history, terminal replay | `src/replay/evidence_test.mbt` | pass |
| Same-time precedence, shared ACKs, conflicting controls, timestamp saturation | `src/replay/evidence_test.mbt`, `ack-controls.log` | pass |
| Invalid typed inputs and mismatched sentinel codes | `src/pgn/encoding_errors_test.mbt` | pass |
| Large depth precision, PGN validation, control characters, payload length context | `src/cli/precision_test.mbt` | pass |
| Per-interface isolation and session key (iface, pgn, source, dst, seq) | `replay interface isolation` test | pass |
| Expire before same-time ingest; equal timestamps keep order | `process_record`; `advance_to`; boundary tests | pass |
| Expired/pending sessions report observed/expected/missing frame sets | `ExpiredSession`, `PendingSession`; missing-5 tests | pass |
| Tombstone expiry not counted as packet loss | `TombstoneExpired` diagnostic; reassembler tests | pass |
| Duplicate, conflict, restart, timeout, EOF, message evidence lines | replay tests `conflict and restart`, `missing-5`, `timeout boundary`; demo-23 | pass |
| Device summary 60928/126996/126464 with lines; identity conflicts preserved | `replay device summary`; `device-summary.log` | pass |
| Declared TX / declared RX / observed TX separate; unknown raw; fragments not counted | `Replay::on_pgn_list`, `add_observed_tx`; device test; unknown PGN test | pass |
| Directed 59904 -> 126996 correlation fields and states | `on_iso_request`, `evaluate_requests`; request test suite | pass |
| Window 2000 ms left-closed right-open; 1999/2000/2001 | `replay request window boundaries` | pass |
| Wrong interface / reversed address / wrong target | `replay request: wrong interface...` | pass |
| Overlapping requests, multiple replies, conflicting negative+product -> ambiguous | corresponding replay tests | pass |
| Pre-request fragment suspicious, cannot confirm | `pre-request fragment makes product suspicious` | pass |
| ACK only / negative controls 1,2,3 / ACK+product matched | `ACK only, negative ACK, ACK plus product`; `negative-ack.log`, `ack-only.log` | pass |
| Window full no reply; EOF before window -> observation_insufficient | missing-5 and timeout tests | pass |
| Broadcast and non-126996 requests excluded | `broadcast and non-126996 requests are excluded` | pass |
| Deterministic JSON: messages/devices/requests/diagnostics, fixed order | `replay_data_json`; demo twice byte-identical | pass |
| `decode-frame` is one classic CAN frame: 0..8 bytes enforced even for unknown PGNs; Fast Packet PGNs require reassembly (`decode` full payload or `replay`) | `CLI decode-frame rejects non-classic frame data even for unknown PGN`; `run_decode_payload` checks | pass |
| `Replay::finish` terminal and idempotent | `finish` idempotence assertion | pass |
| CLI `replay --file ... --json`, exit codes 0/2/3/4, stdout data on errors | `CLI replay ...` tests; `malformed.log` exit 3; protocol error test exit 4 | pass |
| Native file adapter only in `cmd/n2k`; other targets build | `cmd/n2k/main.mbt` `#cfg(target="native")`; `moon check --target all` | pass |

## Commands and recorded local run

Environment: Windows, moon `0.1.20261126`, moonc `v1.0.0-rc1+3c0520448`.

```text
moon fmt --check                        exit 0
moon check --target all --deny-warn     exit 0
moon build --target all                 exit 0
moon test --target all                  exit 0
  wasm      : Total tests: 177, passed: 177, failed: 0.
  wasm-gc   : Total tests: 177, passed: 177, failed: 0.
  js        : Total tests: 177, passed: 177, failed: 0.
  native    : Total tests: 177, passed: 177, failed: 0.
moon run cmd/n2k --target native -- selftest          exit 0
moon run examples/basic_decode --target native        exit 0
moon run examples/virtual_vessel --target native      exit 0
replay demo-23.log --json                             exit 0, request matched, product line 23
replay missing-5.log --json                           exit 0, IncompleteAtEof missing [5]
replay negative-ack.log --json                        exit 0, negative_ack NAK
replay ack-only.log --json                            exit 0, ack_only
replay device-summary.log --json                      exit 0, device 36 summary complete
replay malformed.log --json                           exit 3, ok=false, 9 format diagnostics + 1 processed record
```

## Verifying the packaged library

In a fresh MoonBit module outside any local workspace, run
`moon add CGYH/moonn2k@0.2.0`. Add the following imports to the consumer
package's `moon.pkg`:

```moonbit
import {
  "CGYH/moonn2k/src/pgn",
  "CGYH/moonn2k/src/replay",
} for "test"
```

Save this as `replay_test.mbt` in that package and run `moon test`:

```moonbit
///|
test "public registry and directed product request" {
  assert_eq(@pgn.default_registry().supported().length(), 20)
  let replay = @replay.Replay::new(@replay.ReplayConfig::default())
  replay.ingest_line("(0.000000) can0 18EA2496#14F001", 1)
  replay.ingest_line("(0.010000) can0 18E89624#01FFFFFFFF14F001", 2)
  assert_eq(replay.finish().requests[0].status, "negative_ack")
}
```

## Known gaps / not claimed

- Official NMEA 2000 full-text conformance (the standard text is not held)
  and product certification (not claimed).
- Differential testing against a second implementation is not automated;
  layouts and sentinels are pinned to the canboat JSON with hand-built
  vectors.
- Hardware, sockets, real-time bus timing, full J1939 TP, online address
  management, and Web UI are out of scope.
