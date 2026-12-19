# Changelog

All notable changes to moonn2k are documented here.
Format based on Keep a Changelog; versioning is SemVer-ish (0.x during development).

## [0.2.0] - 2026-12-19 (repository release; not yet published to mooncakes.io)

### Added
- 20-PGN support set (canboat@6ce848c6 layouts and lookup tables):
  59392 ISO Acknowledgement, 126464 PGN List, 127245 Rudder,
  127251 Rate of Turn, 127257 Attitude, 127258 Magnetic Variation,
  128259 Speed, 129033 Time & Date, 129283 Cross Track Error,
  129539 GNSS DOPs — in addition to the historical 10-PGN scope.
- Per-field sentinel model from the pinned canboat JSON: `UnknownValue` maps
  to `NotAvailable`, `OutOfRangeValue` and `ReservedValue` are distinct values,
  unnamed lookup raws stay `Lookup(raw, None)`, and valid zero is never a
  sentinel. `PgnField` now carries `unknown_raw`, `out_of_range_raw` and
  `reserved_raw`.
- PGN 126464 variable-length list layout (`1 + 3n`, `0 <= n <= 74`, 1..223
  bytes after reassembly): dedicated decode/encode path, structural length
  errors, unknown function code preservation, and Fast Packet support for
  1/4/7-byte short payloads for this PGN only.
- Pure MoonBit `src/replay` package: candump-style line parser, 64-bit
  microsecond timeline through reassembly, per-interface
  FastPacket reassembly, evidence lines for every delivered message, timeout
  vs EOF diagnostics, device summary (`claimed`/`product`/`pgn_list`
  observations, declared vs observed PGNs, identity conflict flag), and
  directed 59904 -> 126996 request correlation over a 2000 ms window.
- `replay --file <path> [--json]` CLI command; the native `cmd/n2k` entry uses
  `moonbitlang/core/async/fs` for file reading. Other targets report that
  replay needs the native file reader.
- Native END-OF-FILE and timeout diagnostics now include observed frame
  counters, expected frame count and the missing-counter set (set difference),
  not just a received count. Completion tombstones are reported separately as
  `TombstoneExpired` and never counted as packet loss.
- Fixtures: `fixtures/pgn20-vectors.json`, `fixtures/replay/*.log` and
  `fixtures/replay/README.md`.

### Changed
- Known fixed-layout PGNs now require the exact payload length before field
  decoding; violations raise `InvalidPayloadLength(pgn, expected, actual)` and
  CLI errors include structured `code`, `message`, `context`.
- `decode-frame` and `decode` take transport kind from the registry metadata
  for known PGNs; an over-long single-frame payload is no longer reclassified
  as Fast Packet.
- Display precision increased to up to 11 decimals (trailing zeros trimmed):
  `54.0123456`, `-10.0987654`, `-0.01`, `0.00000003125` are rendered exactly;
  `raw_fields` uses signed decimals for signed fields.
- 127250 and 129026 Reference raw 3 now decodes to `NotAvailable` (declared
  UnknownValue) instead of the old `"Simulator"` name.
- 130306 Reference names follow the pinned lookup: 3 `True (boat referenced)`,
  4 `True (water referenced)`, 2 `Apparent`.
- 126993 controller/equipment states and 60928 manufacturer/device-class/
  industry lookups now decode as lookups with their declared sentinels.
- `moon.mod` version and `@cli.VERSION` bumped to `0.2.0` (two literals kept
  in sync). The 0.1.2 scope is now historical.
- Tests: 177 per target (was 117); old 10-PGN tests updated to the strict and
  sentinel contract; new replay, 126464 and new-PGN suites added.

- The old placeholder root package and `hello()` were removed. Import
  subpackages such as `CGYH/moonn2k/src/pgn` and `CGYH/moonn2k/src/replay`.
- Explicit sentinel variants must match their declared field codes. Numeric
  fields reject text, opaque bytes and negative values for unsigned fields.

### Fixed
- Reassembly now retains microsecond precision across long logs. Timeout
  and restart clear evidence. Staged length errors cite their original lines.
- Same-time predecessors cannot answer a later request. Shared responses and
  conflicting negative controls retain all candidate lines as ambiguous.
- JSON rendering escapes control characters and scales large raw counts
  without adding spurious fractional digits.
- `Replay::finish` is now terminal and idempotent: a second call returns the same result without appending duplicate `IncompleteAtEof` diagnostics or re-evaluating requests.
- Reassembler no longer leaves a phantom session after a one-frame (<= 6
  payload bytes) 126464 transfer completes on its first frame.
- `decode-frame` now enforces the classic CAN frame limit (0..8 data bytes) even for unknown PGNs, and rejects known Fast Packet PGNs because one frame is not a complete message; complete reassembled payloads still decode through `decode` or `replay`.
- `Replay` per-interface reassemblers and evidence traces prevent a frame on
  `can1` from filling a gap on `can0`, and a restarted session no longer
  credits old fragment lines to the new transfer.
- EOF no longer advances the clock; a request whose window has not closed is
  `observation_insufficient`, not a definite no-reply.

### Not done / not claimed
- 0.2.0 has not been published to mooncakes.io (the published package is
  0.1.2). No official NMEA certification claim.
  Hardware, sockets, full J1939 TP, online address management and Web UI remain
  out of scope.

## [0.1.2] - 2026-11-27

Neither defect below is fixed by 0.1.1: that version is published and
immutable, and its artifact still announces the old version number and ships
the old example.

### Fixed
- The CLI JSON envelope reported `"version":"0.1.0"` while the module had
  already moved to 0.1.1: `@cli.VERSION` and `moon.mod`'s `version` are two
  independent literals with nothing cross-checking them. The constant now
  says 0.1.2 and carries a comment stating the bump obligation; the envelope
  test asserts against the constant instead of a hard-coded string, so a
  future bump cannot silently rot the assertion.

### Changed
- `examples/basic_decode` actually decodes now. It previously parsed the
  CAN identifier, printed it, and told the reader to run the CLI — which made
  the only "minimal example" in the repository a demonstration of one
  accessor. It now builds a `Message` from the frame, runs it through the
  default registry and prints each field's raw value next to its physical
  quantity: `Latitude: raw=540123456 -> 54.012346`. That matches the
  reference vector recorded in `docs/compliance.md`, so the example output is
  itself checkable.

## [0.1.1] - 2026-11-27

Toolchain and CI correctness release. **No behavioural change**: no payload
layout, JSON envelope key or exit code was touched.

### Changed
- Toolchain moved from release `0.1.20261104` (moonc v0.10.20) to
  `0.1.20261126` (moonc v1.0.0-rc1), which is the version the project now
  targets and the minimum the CI enforces (`.moonc-minimum`).
- Published to mooncakes.io as `CGYH/moonn2k` 0.1.1 (Apache-2.0). Consumers
  install it with `moon add CGYH/moonn2k`; the package page and generated API
  docs are at <https://mooncakes.io/docs/CGYH/moonn2k>. This version is
  immutable: corrections ship as 0.1.2.
- `moon fmt` output for multi-line enum constructor payloads now carries a
  trailing comma on the last field; four declarations in
  `src/protocol/error.mbt` and `src/registry/decode.mbt` were reordered by
  the new formatter. Formatting only.

### Fixed
- CI never reached its `check` and `test` steps: the toolchain step was named
  "pinned by .moonbit-version" but only ran the unpinned installer, so the
  runner silently used a newer formatter than the local pin and
  `moon fmt --check` aborted the job at step 4. The step is now honest about
  what is possible: the MoonBit CDN serves only the `latest` archive (every
  versioned path answers `403 Forbidden`), so the release cannot be pinned at
  download time. CI therefore installs `latest` and asserts the compiler floor
  from `.moonc-minimum`, failing the job if `moonc` is older — including on a
  cache hit. `.moonbit-version` now documents the release verified locally and
  a mismatch produces a warning instead of a false reproducibility claim.
- CI now also runs `moon build` and a CLI/examples smoke job, so the
  check / build / test triple is covered on all three targets.

## [0.1.0] - 2026-11-12

Initial 10-PGN scope: 117 tests running on wasm-gc, JS and native.

### Added
- Identifier layer: 29-bit CAN ID parse/construct, PDU1/PDU2 split,
  PGN derivation, strict/lenient reserved-bit modes.
- Frame layer: classic CAN frame with 0..8 byte invariant, canonical hex
  codec.
- Bits layer: bounded LSB-first BitReader/BitWriter, 1..64-bit windows,
  signed/unsigned, structured bounds errors.
- Fast Packet sender: 9..223 bytes, declared-length headers, 0xFF final
  padding, all-length round-trip.
- Fast Packet reassembler: session state machine with bounded staging,
  idempotent duplicates, conflict rejection, restarts, injected clock,
  expiring tombstones, session caps, at-most-once completion.
- Codec/registry: FieldValue model (raw + physical), instance-scoped PGN
  registry, unknown-PGN passthrough, field-context errors.
- Typed codecs for 59904, 60928, 126992, 126993, 126996, 127250, 128267,
  129025, 129026, 130306 with layouts pinned to canboat@6ce848c6 and
  reference vectors in fixtures (including a Fast Packet end-to-end test).
- Deterministic simulator: "basic" scenario with virtual time steps.
- CLI: id / decode / decode-frame / fast-send / simulate / selftest with
  JSON envelopes and exit codes 0/2/3/4/6.
- CI: fmt/check/test gates on wasm-gc, js and native.
- Docs: architecture, protocol scope, testing, PGN support matrix,
  verification, and third-party pinning.

### Notes
- Toolchain verified against 0.1.20261104 via .moonbit-version.
- NA patterns and final-frame padding are documented engineering choices,
  not standard constants.
