# Protocol scope

See [compliance.md](compliance.md) for the target NMEA 2000 version, the
precise 0.2.0 endpoint and worked message input/output examples.
The 0.1.2 scope (10 PGNs, no log replay) is historical.

## What 0.2.0 includes

- Extended 29-bit CAN ID parsing and construction: priority, reserved bit,
  data page, PDU format/specific, source address, PDU1/PDU2 split, PGN
  derivation.
- Classic CAN frame model with a hard 0..8 byte invariant and a canonical
  hex codec (input: any case, space/colon separators; output: lowercase,
  compact).
- Bounded bit-level reader/writer (1..64 bit windows, LSB-first, signed and
  unsigned, structured bounds errors).
- Fast Packet sender: 9..223 byte payloads for ordinary PGNs; **PGN 126464**
  may be 1..223 bytes. First frame 6 bytes + declared length, later frames
  7 bytes, 0xFF padding on short final frames (engineering choice), sequence
  ids 0..7, at most 32 frames.
- Fast Packet reassembler: session table keyed by
  `(pgn, source, destination, sequence_id)`, bounded staging without a
  first frame, idempotent duplicates, conflicting-duplicate rejection,
  restart on a new first frame, injected clock, expiring completion
  tombstones, session/staging caps, at-most-once completion.
- Typed codecs for exactly **20 PGNs** (see the support matrix in the README
  and `pgn-support.md`): 59392, 59904, 60928, 126464, 126992, 126993, 126996,
  127245, 127250, 127251, 127257, 127258, 128259, 128267, 129025, 129026,
  129033, 129283, 129539, 130306.
- Strict fixed-length validation; PGN 126464 variable-length list layout
  (`1 + 3n`, `0 <= n <= 74`).
- Per-field sentinel handling from the pinned canboat data: UnknownValue ->
  NotAvailable, OutOfRangeValue / ReservedValue as distinct states, unnamed
  lookup values preserved; valid zero never confused with sentinels.
- Registry-based routing: unknown PGNs pass through as data; known-PGN
  failures carry PGN and field context.
- Pure-MoonBit replay package (`src/replay`): candump-style line parser,
  64-bit microsecond timeline, per-interface reassembly isolation, evidence
  lines per message/fragment, timeout/EOF distinction, device summary
  (60928/126996/126464, declared vs observed PGNs) and directed 59904 ->
  126996 request correlation over a 2000 ms left-closed/right-open window
  with matched / negative_ack / ack_only / no_reply / observation_insufficient
  / ambiguous / not_eligible states.
- Deterministic scenario simulator ("basic") and a native CLI with seven
  commands: `id`, `decode`, `decode-frame`, `fast-send`, `simulate`,
  `replay`, `selftest`, plus `help`.
- Native-only file adapter for `replay` uses `moonbitlang/core/async/fs` in
  `cmd/n2k`; other targets compile a synchronous entry that reports replay
  needs the native file reader. The pure core never reads files, touches a
  wall clock, or opens sockets.

## What 0.2.0 explicitly does not include

- No hardware, socket, file I/O or wall-clock access in the pure core.
- No J1939 transport protocol (TP.BAM / TP.CM) beyond the NMEA 2000 Fast
  Packet variant; no complete J1939 TP.
- No J1939-71/J1939-73 beyond the listed PGNs, no online address management
  state machine, no external certification claim.
- No proprietary PGN guesses and no full CANboat analyzer/common source
  translation.
- No repeating field groups other than the 126464 PGN list.
- No Web UI, no graphics GUI.
- No performance claims: nothing here is benchmarked against other
  implementations.
- No NMEA 2000 certification conformance claims of any kind.

## Honest limits

- Field layouts come from the canboat project's reverse-engineered database
  (Apache-2.0), not from the NMEA association's official field database.
- The canboat sentinels and lookup tables are reproduced for the 20 listed
  PGNs; where the official text is unavailable, the project documents that
  limit instead of claiming official conformance.
- Fast Packet timeout default (1000 ms), the 2000 ms request correlation
  window, final-frame 0xFF padding, and resource caps are project choices.
- Request correlation is time association of broadcast Product Information;
  it does not claim to prove causation. Absence from `observed_tx` only means
  no complete transmission was seen in this log; it does not prove a device
  does not support that PGN.
- Out-of-order recovery is a project policy: a Fast Packet transfer whose
  later frames arrive before the first frame is staged (bounded) and recovers
  when the first frame arrives. The fixed CANboat revision used as reference
  would leave that shuffled input incomplete; in-order input should agree.
  This difference is recorded rather than treating the reference program's
  behaviour as the only correct answer.
- Unknown PGNs in replay are carried as raw single-frame records; the replay
  format does not guess a transport for them.

## Replay policies

- Equal timestamps follow physical line order. Every contributing product
  fragment must follow the request. A delivery with earlier fragments is
  listed in `suspicious_lines`. A reply shared by several requests, distinct
  negative controls, or a product together with a negative control yields
  `ambiguous`. ACK alone confirms receipt. A subsequent negative control
  determines the outcome and both lines remain in `reply_lines`.
- A complete product must arrive before the 2000 ms endpoint. Near the maximum
  Int64 timestamp the displayed `window_end_us` saturates. Classification
  uses the actual elapsed time. The 1000 ms fragment timeout is independent.
- Each interface holds up to 32 pending transfers by default. An identical
  first chunk and declared length on the same key are treated as a duplicate
  while a completion record survives. Without a new first frame, later
  fragments on a recently completed key are also suppressed. Sequence reuse
  with an identical prefix cannot be distinguished from retransmission.
  Reusing a key while earlier fragments are in flight can also make ownership
  of those fragments uncertain. Completion history expires at the configured
  timeout or on capacity eviction (16 records by default). After eviction,
  replay may deliver that key again. `TombstoneEvicted` and `TombstoneExpired`
  describe history cleanup.
- `last_notices()` exposes additional events from the most recent reassembler
  call, including a staged fragment rejected once its length becomes known.
  Replay reports the original bad line, keeps valid fragments and returns
  protocol exit code 4. Format errors take priority. The native CLI loads
  the input file and retains its report in memory.
- Device numeric observations retain unsigned wire codes, including declared
  missing codes. Use the message's typed fields to distinguish unavailable,
  reserved and out-of-range values. Product text accepts printable ASCII,
  stops at NUL or 0xFF, and re-encodes with NUL padding.
