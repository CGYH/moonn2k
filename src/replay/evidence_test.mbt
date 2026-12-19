///|
fn replay_log(lines : Array[String]) -> @replay.ReplayResult {
  let r = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    r.ingest_line(line, i + 1)
  }
  r.finish()
}

///|
test "a reused transfer starts with fresh evidence after timeout" {
  let r = replay_log([
    "(0.000000) can0 19ee9624#400a0014f00101f8", "(1.000000) can0 19ee9624#400a0014f00101f8",
    "(1.000001) can0 19ee9624#410112f101ffffff",
  ])
  assert_eq(r.messages[0].lines, [2, 3])
  assert_eq(r.messages[0].first_us, 1000000L)
  assert_eq(r.diagnostics[0].code, "SessionTimeout")
  assert_eq(r.diagnostics[1].received_frames, [0, 1])
}

///|
test "bad staged fragments are reported and never supply evidence" {
  let r = replay_log([
    "(0.000000) can0 19ee9624#4101", "(0.001000) can0 19ee9624#470112f101ffffff",
    "(0.002000) can0 19ee9624#400a0014f00101f8", "(0.003000) can0 19ee9624#410112f101ffffff",
  ])
  assert_true(r.has_protocol_error)
  assert_eq(r.diagnostics[0].line, 1)
  assert_eq(r.diagnostics[1].line, 2)
  assert_eq(r.messages[0].lines, [3, 4])
  assert_eq(r.messages[0].first_us, 2000L)
}

///|
test "a malformed first frame cannot destroy an active transfer" {
  let r = replay_log([
    "(0.000000) can0 19ee9624#400a0014f00101f8", "(0.001000) can0 19ee9624#40000014f00101f8",
    "(0.002000) can0 19ee9624#410112f101ffffff",
  ])
  assert_true(r.has_protocol_error)
  assert_eq(r.messages.length(), 1)
  assert_eq(r.messages[0].lines, [1, 3])
}

///|
test "an immediate short-list completion still reports a restart" {
  let r = replay_log([
    "(0.000000) can0 19ee9624#400a0014f00101f8", "(0.001000) can0 19ee9624#400100ffffffffff",
  ])
  assert_eq(r.diagnostics[0].code, "SessionRestarted")
  assert_eq(r.messages[0].lines, [2])
}

///|
test "timeout depends only on elapsed microseconds since progress" {
  let r = replay_log([
    "(0.000000) can0 18ea2496#14f001", "(0.000999) can0 19ee9624#400a0014f00101f8",
    "(1.000998) can0 19ee9624#410112f101ffffff", "(2147483.647000) can0 19ee9624#400a0014f00101f8",
    "(2147484.647000) can0 18ea2496#14f001",
  ])
  assert_eq(r.messages.length(), 3)
  assert_eq(r.messages[1].lines, [2, 3])
  assert_eq(code_count(r, "SessionTimeout"), 1)
  assert_eq(r.diagnostics[r.diagnostics.length() - 1].code, "SessionTimeout")
}

///|
test "same timestamp never turns an earlier response into a reply" {
  let r = replay_log([
    "(0.000000) can0 18e89624#01ffffffff14f001", "(0.000000) can0 18ea2496#14f001",
  ])
  assert_eq(r.requests[0].status, "observation_insufficient")
  let lines = demo_lines()
  lines[0] = "(0.005000) can0 19f01424#816f6e6e326b2d64"
  lines[1] = "(0.005000) can0 18ea2496#14f001"
  let mixed = replay_log(lines)
  assert_eq(mixed.requests[0].suspicious_lines.length(), 20)
  assert_eq(mixed.requests[0].product_line, None)
}

///|
test "shared or contradictory acknowledgements cannot decide a request" {
  let req = "(0.000000) can0 18ea2496#14f001"
  let nak = "(0.010000) can0 18e89624#01ffffffff14f001"
  let shared = replay_log([req, req, nak])
  for r in shared.requests {
    assert_eq(r.status, "ambiguous")
    assert_eq(r.reply_lines, [3])
  }
  let confirmed = replay_log([
    req, "(0.001000) can0 18e89624#00ffffffff14f001", nak,
  ])
  assert_eq(confirmed.requests[0].status, "negative_ack")
  assert_eq(confirmed.requests[0].control, 1)
  assert_eq(confirmed.requests[0].reply_lines, [2, 3])
  for ctrl in ["02", "03"] {
    let mixed = replay_log([
      req,
      nak,
      "(0.020000) can0 18e89624#" + ctrl + "ffffffff14f001",
    ])
    assert_eq(mixed.requests[0].status, "ambiguous")
    assert_eq(mixed.requests[0].reply_lines, [2, 3])
  }
}

///|
test "request window never wraps at the end of the timestamp range" {
  let r = replay_log([
    "(9223372036854.775800) can0 18ea2496#14f001", "(9223372036854.775807) can0 18e89624#01ffffffff14f001",
  ])
  assert_eq(r.requests[0].status, "negative_ack")
  assert_true(r.requests[0].window_end_us >= r.requests[0].at_us)
}

///|
test "finish freezes messages, device history and diagnostics" {
  let r = @replay.Replay::new(@replay.ReplayConfig::default())
  r.ingest_line("(0.000000) can0 19ee9624#400a0014f00101f8", 1)
  let result = r.finish()
  r.advance_to(2000000L)
  r.ingest_line("(2.000000) can0 18ea2496#14f001", 2)
  assert_eq(result.messages.length(), 0)
  assert_eq(r.finish().diagnostics.length(), 1)
  assert_eq(result.line_count, 1)
}

///|
test "device observations keep raw missing codes and exclude corrupt deliveries" {
  let r = replay_log([
    "(0.000000) can0 18eeff24#ffffffffffffffff", "(0.001000) can0 18ea2496#14f001ff",
  ])
  assert_eq(r.devices[0].address_claims[0].unique_number, 2097151UL)
  assert_eq(r.devices[0].address_claims[0].manufacturer_code, 2047UL)
  assert_eq(r.devices.length(), 1)
  assert_true(r.has_protocol_error)
  assert_eq(r.diagnostics[0].pgn, 59904)
}

///|
test "pending transfers on different destinations have distinct evidence" {
  let r = replay_log([
    "(0.000000) can0 19ee9624#400a0014f00101f8", "(0.001000) can0 19ee9724#410112f101ffffff",
  ])
  assert_eq(r.diagnostics.length(), 2)
  assert_eq(r.diagnostics[0].destination, Some(150))
  assert_eq(r.diagnostics[0].lines, [1])
  assert_eq(r.diagnostics[0].missing_frames, [1])
  assert_eq(r.diagnostics[1].destination, Some(151))
  assert_eq(r.diagnostics[1].lines, [2])
  assert_eq(r.diagnostics[1].expected_frames, None)
}

///|
test "completion history reports capacity eviction separately from loss" {
  let r = @replay.Replay::new({
    ..@replay.ReplayConfig::default(),
    tombstone_capacity: 1,
  })
  r.ingest_line("(0.000000) can0 19ee9624#400100ffffffffff", 1)
  r.ingest_line("(0.001000) can0 19ee9625#400100ffffffffff", 2)
  let res = r.finish()
  assert_eq(res.messages.length(), 2)
  assert_eq(code_count(res, "TombstoneEvicted"), 1)
  assert_eq(res.diagnostics[1].source, 36)
  assert_false(res.has_protocol_error)
}
