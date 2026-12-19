# Testing

## Gates (must pass before delivery)

```bash
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all
moon run cmd/n2k --target native -- selftest
moon run examples/basic_decode --target native
moon run examples/virtual_vessel --target native
moon run cmd/n2k --target native -- replay --file fixtures/replay/demo-23.log --json
moon run cmd/n2k --target native -- replay --file fixtures/replay/missing-5.log --json
```

CI (`.github/workflows/ci.yml`) runs `moon fmt --check` once, then `moon check`
+ `moon build` + `moon test` for each of wasm-gc, JS and native, then a smoke
job for `n2k selftest`, end-to-end decode, both examples, and replay
assertions (demo-23, missing-5, malformed exit code). `.github/scripts/
install-toolchain.sh` installs the toolchain and asserts `moonc >=
.moonc-minimum` even on cache hits.

The compiler floor is asserted rather than pinned because the MoonBit CDN
currently serves only the `latest` alias; `.moonbit-version` records the
release verified locally (`0.1.20261126`, moonc v1.0.0-rc1).

## Test inventory (0.2.0)

| Suite | What it covers |
|---|---|
| identifier | 29-bit parse/construct, PDU1/PDU2, strict/lenient reserved bit, reference vectors |
| hex/frame | empty/8/9 bytes, odd length, bad chars, separators, canonical output |
| bits | 1/8/16/32/64-bit reads, unaligned, signed, bounds, write isolation, random round-trip |
| protocol errors | every error variant, pattern matching, structured code/message/context, diagnostics |
| fast packet send | lengths 8/9/13/14/223/224, headers, padding, full-length round-trip, 126464 short payloads |
| fast packet recv | order, duplicates, conflicts, staging, restarts, timeouts, caps, tombstones, pending snapshot |
| registry/codec | instance isolation, matrix order, scaling, lookup, sentinels (Unknown/OutOfRange/Reserved), passthrough, strict length errors, 126464 list encode/decode |
| PGN | 20 PGNs: normal/NA/bounds/truncation/round-trip/reference vectors, 126464 n=0/1/3/74/75, short Fast Packet routes, generic 8..224 boundaries |
| replay | malformed line codes, backward time, demo-23, missing-5, 1109/1110 ms timeout, interface isolation, conflict/restart, device summary, request window 1999/2000/2001 ms, wrong interface/address/target, ACK-only/negative/ACK+product, suspicious late product, overlapping requests, multiple replies, conflicting negative+product, broadcast/other target, unknown PGN, explicit time advance |
| simulator | determinism, time steps, transports, stack pass-through, field equality |
| CLI | `id`/`decode`/`decode-frame`/`fast-send`/`simulate`/`replay`/`selftest`, exit codes 0/2/3/4/6, stream separation, envelope shape, strict length, numeric precision, enum fixes, replay format/protocol error envelopes |

Current verified totals on all four test targets: **159 tests, 159 passed,
0 failed** (wasm, wasm-gc, JS, native). The 0.1.2 baseline had 117 tests; the old 10-PGN
tests were updated to the strict-length/sentinel contract rather than deleted,
and the earlier `hello` bootstrap placeholder was removed.

## Reference vectors and fixtures

- `fixtures/identifier.json` — hand-derived CAN ID vectors.
- `fixtures/fast_packet.json` — segmentation vectors for 9/13/14/223-byte
  payloads.
- `fixtures/pgn-vectors.json` — 0.1.2 PGN payload vectors derived from the
  pinned canboat layouts.
- `fixtures/pgn20-vectors.json` — the 20-PGN vectors, sentinels and
  lookup expectations.
- `fixtures/replay/` — synthetic candump logs with independent expectations in
  `fixtures/replay/README.md`:
  `demo-23.log`, `missing-5.log`, `negative-ack.log`, `ack-only.log`,
  `ack-controls.log`, `device-summary.log`, `malformed.log`.

Round-trip tests prove internal consistency only; wire compatibility rests on
the pinned canboat layouts and hand-derived vectors (THIRD_PARTY.md).

## Determinism and time

- Core and replay packages take injected time. Replay stores 64-bit
  microseconds, subtracts the first valid timestamp before converting to
  relative Int32 milliseconds for the reassembler (floor rounding), and handles
  relative overflow by expiring everything at a safe clock then rebasing.
- EOF does not advance time: `finish()` reports incomplete sessions as
  `IncompleteAtEof`; only `advance_to` / later records trigger
  `SessionTimeout`.
- Same input and configuration produce deterministic JSON ordering: messages
  in completion order, devices sorted by (interface, source), requests in file
  order, diagnostics in event order with stable fields.

## What is deliberately not tested

- Timing beyond the injected clock (no sleeps anywhere).
- Real CAN hardware or socket I/O (out of scope by design).
- Snapshot equality across MoonBit versions (toolchain floor/version recorded).
- Official NMEA certification vectors (not held by this project).

## Replay exit codes

- `0`: analysis completed; missing fragments / no reply / negative ack are
  findings.
- `2`: usage error (missing `--file`).
- `3`: unreadable file or malformed/backward-time log lines.
- `4`: protocol bad frame / known-PGN decode failure.
- `6`: selftest failure.

For `replay --json`, the analysis envelope is always written to stdout with
processed records; on errors `ok=false`, `error.code` is
`ReplayFormatErrors` or `ReplayProtocolErrors`, and format errors win when
both occur.
