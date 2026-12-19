# moonn2k

[![CI](https://github.com/CGYH/moonn2k/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/CGYH/moonn2k/actions/workflows/ci.yml)
[![mooncakes](https://img.shields.io/badge/mooncakes.io-0.2.0-blue)](https://mooncakes.io/docs/CGYH/moonn2k)

**moonn2k** is a pure-MoonBit, offline-verifiable NMEA 2000 protocol toolkit:
extended 29-bit CAN ID / PGN parsing, single-frame and Fast Packet codecs,
typed field codecs for **20 selected PGNs**, a candump-style log replay with
device/request diagnostics, deterministic virtual devices and a native CLI —
all testable without marine hardware or network access.

Version **0.2.0** expands the original 10 PGNs to 20 and adds offline
log replay. The [replay examples](fixtures/replay/README.md) show how to
trace a product request to a complete response, a rejection or missing
fragments. Hardware drivers and full J1939 transport are outside the
[protocol scope](docs/protocol-scope.md).

## Why this project

NMEA 2000 is more than "parse 8 bytes": a message must first get past a 29-bit
CAN ID (PDU1/PDU2), possibly be reassembled across up to 32 Fast Packet frames
with out-of-order, duplicate and conflicting inputs, and then decoded
bit-by-bit with per-field scaling, lookups, and declared Unknown / OutOfRange /
Reserved sentinels. moonn2k models each layer explicitly in MoonBit, with an
injected clock and structured errors, so every behaviour is reproducible on
wasm-gc, JS and native.

Unlike CAN/J1939 toolkits, moonn2k:

- targets the marine application layer (NMEA 2000 PGNs) end to end;
- keeps the core free of I/O, wall-clock time and hardware access;
- treats unknown PGNs as data (passthrough), never as failures;
- pins every external field-layout reference to a fixed upstream commit;
- turns a candump-style log into evidence-line-traceable messages, device
  summaries and directed-request correlation results.

## Support matrix (20 PGNs)

| PGN | Name | Transport | Notes |
|---:|---|---|---|
| 59392 | ISO Acknowledgement | single frame | Control 0 ACK / 1 NAK / 2 Access Denied / 3 Address Busy |
| 59904 | ISO Request | single frame | 24-bit requested PGN; exactly 3 bytes |
| 60928 | ISO Address Claim | single frame | 64-bit NAME bit field + lookups |
| 126464 | PGN List (Transmit and Receive) | Fast Packet | 1-byte Function Code + n x 24-bit PGN, 0 <= n <= 74 |
| 126992 | System Time | single frame | date + 0.0001 s time |
| 126993 | Heartbeat | single frame | transmit offset, sequence, controller/equipment states |
| 126996 | Product Information | Fast Packet | 4 x 32-byte text fields, 134 bytes |
| 127245 | Rudder | single frame | signed angle order and position |
| 127250 | Vessel Heading | single frame | signed deviation/variation, lookup |
| 127251 | Rate of Turn | single frame | signed 32-bit, 3.125e-8 rad/s per count |
| 127257 | Attitude | single frame | signed yaw/pitch/roll |
| 127258 | Magnetic Variation | single frame | source lookup, date, signed variation |
| 128259 | Speed | single frame | water/ground speed, water reference type, direction |
| 128267 | Water Depth | single frame | 32-bit depth, signed offset, range |
| 129025 | Position, Rapid Update | single frame | signed 1e-7 degrees |
| 129026 | COG & SOG, Rapid Update | single frame | reference lookup |
| 129033 | Time & Date | single frame | date, time, signed local offset (minutes x 60 s) |
| 129283 | Cross Track Error | single frame | mode, navigation terminated, signed XTE |
| 129539 | GNSS DOPs | single frame | desired/actual mode, signed HDOP/VDOP/TDOP |
| 130306 | Wind Data | single frame | reference codes 0..4 (3 boat, 4 water true wind) |

Field layouts are verified against the canboat project's `docs/canboat.json`
pinned at `canboat/canboat@6ce848c6048ae81414c90dd3cee57699f98c6738`
(SchemaVersion 2.8.0), including per-field UnknownValue, OutOfRangeValue and
ReservedValue. See `THIRD_PARTY.md`, `docs/pgn-support.md` and
`fixtures/pgn20-vectors.json`.

Strict length policy: fixed layouts require the exact byte length. Shorter
upstream `MinLength` variants (e.g. 132 bytes for 126996, 6 bytes for 127258)
are rejected with a PGN/expected/actual error; 59904 is exactly 3 bytes with no
padding, and 126464 validates `1 + 3n` bytes after reassembly.

## Install

To use the library in another MoonBit project, run this in the consuming
module:

```bash
moon add CGYH/moonn2k@0.2.0
```

Import the subpackages you need in `moon.pkg`, for example
`"CGYH/moonn2k/src/pgn"` for `@pgn.default_registry()` and
`"CGYH/moonn2k/src/replay"` for `@replay.Replay`. See the
[package and API docs](https://mooncakes.io/docs/CGYH/moonn2k).
Run the CLI examples below from a checkout of this repository.

## Build from source

Requirements: **moonc >= `1.0.0-rc1`** (declared in `.moonc-minimum` and
enforced by CI). The code in this repository was verified with release
`0.1.20261126` (recorded in `.moonbit-version`).

Install the toolchain:

```bash
# Linux / macOS
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
# Windows (PowerShell)
#   Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
#   irm https://cli.moonbitlang.com/install/powershell.ps1 | iex

moon version --all          # moonc must be >= 1.0.0-rc1
```

Note that the installers accept a version argument in principle, but the
MoonBit CDN currently serves only the `latest` alias — every versioned
archive path answers `403 Forbidden`. The compiler floor is therefore
enforced by an assertion rather than by pinning the download; see
`.github/scripts/install-toolchain.sh`.

From a fresh checkout, run the following commands.

```bash
git clone https://github.com/CGYH/moonn2k.git
cd moonn2k
moon check --deny-warn
moon test
moon run cmd/n2k --target native -- id 0x19F80196
```

Expected output:

```text
raw=0x19f80196 priority=6 data_page=1 pdu_format=248 pdu_specific=1 source=150 pgn=129025 pdu=PDU2
```

### CLI tour

```bash
# Explain a 29-bit CAN ID (JSON envelope)
moon run cmd/n2k --target native -- id 0x18EAFFFE --json

# Decode a Position, Rapid Update payload
moon run cmd/n2k --target native -- decode --pgn 129025 --hex 40a13120fa0cfbf9 --json

# Decode one classic CAN frame (data 0..8 bytes; known PGNs take their
# transport from the registry, not from payload length)
moon run cmd/n2k --target native -- decode-frame --id 0x19F80196 --data 40a13120fa0cfbf9 --json

# Encode/decode the variable PGN list (PGN 126464)
moon run cmd/n2k --target native -- decode --pgn 126464 --hex 0014F00101F80112F101 --json

# Segment a payload into Fast Packet frames (PGN 126464 also accepts 1..8 bytes)
moon run cmd/n2k --target native -- fast-send --id 0x19F80505 --hex 00112233445566778899aabbccddeeff --json

# Replay a candump-style log: messages, devices, requests, diagnostics
moon run cmd/n2k --target native -- replay --file fixtures/replay/demo-23.log --json
moon run cmd/n2k --target native -- replay --file fixtures/replay/missing-5.log --json
moon run cmd/n2k --target native -- replay --file fixtures/replay/turn-demo.log --json

# Run the deterministic scenario (25 frames, 5 single + 20 fast packet)
moon run cmd/n2k --target native -- simulate --scenario basic --json

# Internal consistency checks (exit 0 / 6)
moon run cmd/n2k --target native -- selftest
```

### Replay input and output

Input is a candump-style text log, one physical line per record:

```text
(seconds.microseconds) interface 8-hex-extended-ID#data-hex
(0.000000) can0 18EA2496#14F001
(0.005000) can0 19F01424#816f6e6e326b2d64
```

- LF/CRLF, upper/lower hex; blank lines are skipped but physical line numbers
  from 1 are preserved.
- `replay` JSON `data` always contains `messages`, `devices`, `requests`,
  `diagnostics`, plus `line_count`, `valid_records`, `error_records`,
  `end_time_us`, `has_format_error`, `has_protocol_error`.
- Every delivered message carries `line` (completion line), `lines` (all
  contributing physical lines, sorted), `frame_lines` (counter -> line),
  `first_us`, `completed_us`, `payload_hex`, `fields` and `raw_fields`.
- `devices` are keyed by `(interface, source)` and keep separate
  `address_claims` (60928), `product_infos` (126996) and `pgn_lists` (126464)
  observations with their lines; `declared_tx`/`declared_rx` come only from
  valid 126464 Function Code 0/1. `observed_tx` includes decoded messages and
  unknown raw frames. Incomplete transfers and known payloads with decoding
  errors supply no device evidence.
- Directed 59904 requests for 126996 are correlated over a left-closed,
  right-open 2000 ms window: `matched`, `negative_ack` (controls 1/2/3),
  `ack_only` (control 0), `no_reply`, `observation_insufficient` or
  `ambiguous`. Broadcast requests and other target PGNs are `not_eligible`.
  Product information is broadcast; `matched` means time association, not
  proven causation.
- Malformed lines get a line-numbered diagnostic and never join the next
  valid message. File end does **not** advance time; incomplete sessions are
  reported as `IncompleteAtEof` with `received_frames` / `missing_frames`.
  These are zero-based counters. Diagnostic `lines` gives one-based source
  lines and `destination` distinguishes PDU1 transfers to different devices.
  See [replay policies and limits](docs/protocol-scope.md#replay-policies).

Exit codes: `0` success, `2` usage, `3` input/format, `4` protocol, `6`
selftest failure. Usage and file-open failures go to stderr. After the file
is read, `replay --json` writes the analysis envelope
to stdout (processed records included); on format/protocol errors `ok` is
false, an `error` object is present and the exit code is 3 or 4 (format takes
priority). Valid logs with missing fragments, no reply or explicit negative
acknowledgements are findings and still exit 0.

## Development

```bash
moon fmt --check                 # formatting gate
moon check --target all --deny-warn   # compile gate
moon build --target all
moon test --target all           # 177 tests per backend
moon run cmd/n2k --target native -- selftest
moon run examples/basic_decode --target native
moon run examples/virtual_vessel --target native
```

The pure core never reads files, never touches the wall clock and never opens
a network socket. Fast Packet reassembly receives its time at every call site
in milliseconds or microseconds. Replay uses 64-bit microseconds throughout.
File reading for `replay` lives only in `cmd/n2k`'s native adapter
(`moonbitlang/core/async/fs`); other targets compile the synchronous entry and
report that replay needs the native file reader.

CI installs the toolchain, runs the format gate, `moon check --target
<target> --deny-warn`, `moon build` and `moon test` for wasm-gc, JS and
native, then runs CLI/examples smoke and replay assertion steps (normal log,
missing-fragment log and the malformed-line exit code).

## Repository layout

```text
src/protocol      errors, diagnostics
src/identifier    29-bit CAN ID, PGN model
src/frame         CAN frame, hex codec
src/bits          bounded BitReader / BitWriter (LSB-first)
src/message       Message / Transport model
src/fast_packet   sender segmentation, reassembler state machine
src/codec         FieldValue model
src/registry      PGN metadata, router, generic encode/decode
src/pgn           the 20 PGN layouts + lookup tables + typed helpers
src/replay        pure replay parser, reassembly evidence, device/request logic
src/simulator     deterministic scenario devices
src/cli           command logic, JSON envelopes, replay rendering
cmd/n2k           native entry point + native-only file adapter
fixtures          pinned reference vectors and replay logs
docs              architecture, scope, testing, support matrix, acceptance
examples          minimal runnable examples
```

## License

Apache-2.0. Third-party reference sources are documented in `NOTICE` and
`THIRD_PARTY.md`. NMEA 2000 is a proprietary standard of the National Marine
Electronics Association; this is an independent implementation based on
public information, not endorsed by or affiliated with NMEA.

## Status

0.2.0: 20 PGNs, strict payload lengths and declared sentinels, variable
126464 list, 64-bit replay time, device summary and ISO request correlation.
The 0.1.2 scope (10 PGNs, no replay) remains documented as historical.
AI coding tools assisted with implementation, tests and documentation.
See [verification](docs/acceptance.md) for reproducible checks.
