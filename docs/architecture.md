# Architecture

## Layering

```text
  cmd/n2k (platform glue: argv -> Output -> stdout/stderr/exit)
     │  native-only: async/fs file reader for `replay`
  src/cli       command logic, JSON envelopes, replay rendering
  src/simulator deterministic virtual devices
     │
  src/replay    pure line parser, per-interface reassembly, evidence,
     │          device summary, 59904 -> 126996 correlation
  src/pgn       20 PGN layouts, lookup tables, typed helpers
  src/registry  PGN metadata, router, generic encode/decode
  src/codec     FieldValue model
     │
  src/message        Message / Transport
  src/fast_packet    sender segmentation, reassembler state machine
  src/frame          CAN frame, hex codec
  src/identifier     29-bit CAN ID, PGN
  src/bits           bounded BitReader / BitWriter
  src/protocol       ProtocolError, Diagnostic
```

## Why core and CLI are separated

The pure packages (`src/**` except `src/cli`, and `cmd/**`) compile to wasm,
wasm-gc, JS and native with zero platform surface: no files, no sockets, no
wall clock. All protocol decisions are testable on all test targets and the
library is consumable from a browser or embedded wasm host without dragging
command-line concerns along.

File access for `replay` is deliberately confined to the native `cmd/n2k`
adapter (`moonbitlang/core/async/fs`). `src/cli` only receives already-split
lines (`run_replay_lines`), so its replay tests stay pure and identical on
every target. Non-native targets compile a synchronous entry that reports
replay needs the native file reader.

## Why Fast Packet uses explicit session state

Fast Packet transfers are multi-frame conversations: frames arrive out of
order, duplicated, conflicting, or interleaved across senders. A pure function
cannot express "which frames have we already seen". The reassembler keeps an
explicit, bounded session table keyed by `(pgn, source, destination,
sequence_id)`, with two states per session: `AwaitingFirstFrame` (bounded
staging of later frames) and `Active` (declared length known, payload buffer
allocated). Policies — idempotent duplicates, conflicting duplicates, restarts,
session caps, tombstones — are fixed, documented and individually tested.

PGN 126464 is a Fast Packet PGN whose reassembled list may be 1..8 bytes
(`1 + 3n`). The reassembler allows declared lengths 1..223 for that PGN only;
every other Fast Packet PGN still needs 9..223 bytes. A completed transfer
whose last needed frame is the first frame (small 126464 list) is removed from
the session table immediately; EOF never reports a phantom pending session.

## Why the clock is injected

Timeouts decide when sessions die, but the canboat documentation does not
define a standard timeout value. moonn2k therefore treats `timeout_ms` as
configuration and time as a parameter: `ingest(frame, now_ms)` and
`expire(now_ms)` take virtual time explicitly. Tests advance time
deterministically and verify behaviour at `timeout - 1`, exactly at `timeout`,
and after. The default (1000 ms) is documented as a project choice.

Replay uses `ingest_us` and `expire_us` with 64-bit microsecond timestamps.
The elapsed time since the last accepted fragment is compared directly to
`timeout_ms * 1000`. An unrelated earlier record cannot change rounding at
the timeout boundary. Millisecond API calls convert their inputs once.

## Replay state model

`Replay` owns:

- `reassemblers`: one `FastPacketReassembler` per interface (interface isolation);
- `traces`: per-session `frame counter -> (line, at_us)` evidence, including
  staged frames. Evidence is discarded on timeout, restart or completion,
  and rejected staged frames lose their individual entries.
- `messages`: delivered messages with `lines`, `frame_lines`, `first_us`,
  `completed_us` and decoded fields;
- `devices`: per (interface, source) arrays of 60928 / 126996 / 126464
  observations plus `declared_tx`, `declared_rx`, `observed_tx`, and an
  `identity_conflict` flag when claims/product identity changes at the same
  address;
- `requests`, `products`, `acks`: enough event data to evaluate correlation at
  `finish()` using absolute Int64 microseconds. The caller feeds physical
  lines in increasing order. Timestamps may tie. The first pass records all
  candidates and counts uses by reply line. The second classifies requests
  without assigning a shared reply to multiple requesters.

`finish()` does **not** advance time. It snapshots live sessions into
`IncompleteAtEof` diagnostics, evaluates requests, sorts devices, and returns
a deterministic `ReplayResult`. It is terminal and idempotent: a second call
returns the cached result without adding duplicate EOF diagnostics.

## Error model

Every failure mode is a typed `ProtocolError` variant carrying structured
context (PGN, field, expected/actual length, offsets, limits). Unknown PGNs
are not errors: the router passes them through as data. CLI errors render the
variant name as `code`, a human message, and ordered `context`. Lenient
parsing attaches non-fatal `Diagnostic` findings instead of failing. File-read errors in the native adapter include the supplied path.

## Bit order

NMEA 2000 uses LSB-first bit numbering. `BitReader`/`BitWriter` assemble
values so bit `i` of the result equals bit `offset+i` of the buffer;
byte-aligned reads behave as little-endian integers. All PGN codecs go through
this one pair of primitives. UnknownValue / OutOfRangeValue / ReservedValue
are compared on the raw bit pattern before signedness or scaling is applied.
