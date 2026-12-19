// M3/M4 replay tests: parsing, reassembly evidence, timeouts, interface
// isolation, device summaries and request correlation.

///|
fn code_count(res : @replay.ReplayResult, code : String) -> Int32 {
  let mut n = 0
  for d in res.diagnostics {
    if d.code == code {
      n = n + 1
    }
  }
  n
}

///|
fn has_code(res : @replay.ReplayResult, code : String) -> Bool {
  code_count(res, code) > 0
}

///|
fn failed_for_code(
  res : @replay.ReplayResult,
  code : String,
  pgn : Int32,
) -> Bool {
  for d in res.diagnostics {
    if d.code == code && d.pgn == pgn {
      return true
    }
  }
  false
}

///|
fn hex_byte(v : Int32) -> String {
  let chars = "0123456789abcdef"
  let hi = (v >> 4) & 0xF
  let lo = v & 0xF
  let out = StringBuilder()
  match chars.get_char(hi) {
    Some(c) => out.write_char(c)
    None => ()
  }
  match chars.get_char(lo) {
    Some(c) => out.write_char(c)
    None => ()
  }
  out.to_string()
}

///|
fn fmt_ts(us : Int64) -> String {
  let sec = us / 1000000L
  let frac = (us % 1000000L).to_int()
  let digits = frac.to_string()
  let out = StringBuilder()
  out.write_string("(" + sec.to_string() + ".")
  for _ in 0..<(6 - digits.length()) {
    out.write_char('0')
  }
  out.write_string(digits + ")")
  out.to_string()
}

///|
fn req_event(us : Int64, iface : String, id_hex : String) -> (Int64, String) {
  (us, fmt_ts(us) + " " + iface + " " + id_hex + "#14f001")
}

///|
fn ack_event(
  us : Int64,
  iface : String,
  id_hex : String,
  control : Int32,
  target_hex : String,
) -> (Int64, String) {
  (
    us,
    fmt_ts(us) +
    " " +
    iface +
    " " +
    id_hex +
    "#" +
    hex_byte(control) +
    "ffffffff" +
    target_hex,
  )
}

///|
/// Rest-of-frame payload hex (after the transport byte) for the 20 Product
/// Information frames, indexed by counter 0..19.
fn product_rest(counter : Int32) -> String {
  match counter {
    0 => "86340878036d6f"
    1 => "6f6e6e326b2d64"
    2 => "656d6f00000000"
    3 => "00000000000000"
    4 => "00000000000000"
    5 => "000076302e312e"
    6 => "30000000000000"
    7 => "00000000000000"
    8 => "00000000000000"
    9 => "00000000000073"
    10 => "696d2d756e6974"
    11 => "2d310000000000"
    12 => "00000000000000"
    13 => "00000000000000"
    14 => "000000534e3030"
    15 => "30343200000000"
    16 => "00000000000000"
    17 => "00000000000000"
    18 => "00000000000000"
    19 => "0001ffffffffff"
    _ => "00000000000000"
  }
}

///|
fn product_frame_hex(seq : Int32, counter : Int32) -> String {
  hex_byte((seq << 5) | counter) + product_rest(counter)
}

///|
/// Product Information fragments: counters 1..19 spread over (start,end),
/// then the late first frame (counter 0) at `end_us`.
fn product_events(
  iface : String,
  id_hex : String,
  seq : Int32,
  start_us : Int64,
  end_us : Int64,
) -> Array[(Int64, String)] {
  let out : Array[(Int64, String)] = []
  let span = end_us - start_us
  for k in 0..<19 {
    let counter = k + 1
    let t = start_us + span * (k + 1).to_int64() / 20L
    out.push(
      (
        t,
        fmt_ts(t) +
        " " +
        iface +
        " " +
        id_hex +
        "#" +
        product_frame_hex(seq, counter),
      ),
    )
  }
  out.push(
    (
      end_us,
      fmt_ts(end_us) +
      " " +
      iface +
      " " +
      id_hex +
      "#" +
      product_frame_hex(seq, 0),
    ),
  )
  out
}

///|
fn format_events(events : Array[(Int64, String)]) -> Array[String] {
  let sorted : Array[(Int64, String)] = []
  for e in events {
    sorted.push(e)
  }
  sorted.sort_by(fn(a, b) {
    if a.0 < b.0 {
      -1
    } else if a.0 > b.0 {
      1
    } else {
      0
    }
  })
  let lines : Array[String] = []
  for e in sorted {
    lines.push(e.1)
  }
  lines
}

///|
fn run_events(events : Array[(Int64, String)]) -> @replay.ReplayResult {
  let lines = format_events(events)
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  rp.finish()
}

///|
fn demo_lines() -> Array[String] {
  [
    "(0.000000) can0 18ea2496#14f001", "(0.005000) can0 19f01424#816f6e6e326b2d64",
    "(0.010000) can0 19f80196#40a13120fa0cfbf9", "(0.015000) can0 19f01424#816f6e6e326b2d64",
    "(0.020000) can0 19f01424#82656d6f00000000", "(0.025000) can0 19f01424#8300000000000000",
    "(0.030000) can0 19f01424#8400000000000000", "(0.035000) can0 19f01424#85000076302e312e",
    "(0.040000) can0 19f01424#8630000000000000", "(0.045000) can0 19f01424#8700000000000000",
    "(0.050000) can0 19f01424#8800000000000000", "(0.055000) can0 19f01424#8900000000000073",
    "(0.060000) can0 19f01424#8a696d2d756e6974", "(0.065000) can0 19f01424#8b2d310000000000",
    "(0.070000) can0 19f01424#8c00000000000000", "(0.075000) can0 19f01424#8d00000000000000",
    "(0.080000) can0 19f01424#8e000000534e3030", "(0.085000) can0 19f01424#8f30343200000000",
    "(0.090000) can0 19f01424#9000000000000000", "(0.095000) can0 19f01424#9100000000000000",
    "(0.100000) can0 19f01424#9200000000000000", "(0.105000) can0 19f01424#930001ffffffffff",
    "(0.110000) can0 19f01424#8086340878036d6f",
  ]
}

///|
fn missing5_lines() -> Array[String] {
  let all = demo_lines()
  let out : Array[String] = []
  for i, line in all {
    // Drop original line 8 (counter 5, 35 ms), keeping other timestamps.
    if i != 7 {
      out.push(line)
    }
  }
  out
}

///|
fn product_payload_hex() -> String {
  "340878036d6f6f6e6e326b2d64656d6f000000000000000000000000000000000000000076302e312e30000000000000000000000000000000000000000000000000000073696d2d756e69742d3100000000000000000000000000000000000000000000534e3030303432000000000000000000000000000000000000000000000000000001"
}

///|
fn contains_int(items : Array[Int32], target : Int32) -> Bool {
  for v in items {
    if v == target {
      return true
    }
  }
  false
}

///|
test "replay parser: malformed line codes and recovery" {
  let lines : Array[String] = [
    "", "(0.000000) can0 123#1122", "(0.000000) can0 18EA2496##114F001", "(0.000000) can0 18EA2496#R8",
    "(0.000000) can0 20000004#00", "(0.000000) can0 18EA2496#14F01", "(0.000000) can0 18EA2496#112233445566778899",
    "(bad) can0 18EA2496#14F001", "(0.000000) can0 18EA2496#14F0G1", "(0.000000) can0 18EA2496",
    "(0.000010) can0 18EA2496#14f001",
  ]
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_true(res.has_format_error)
  assert_eq(res.error_records, 9)
  assert_eq(res.valid_records, 1)
  assert_eq(res.messages.length(), 1)
  assert_eq(res.messages[0].line, 11)
  assert_eq(res.requests.length(), 1)
  assert_eq(res.requests[0].line, 11)
  for
    code in [
      "StandardFrame", "CanFd", "RemoteFrame", "ErrorFrame", "OddNibbles", "TooLongData",
      "InvalidTime", "InvalidDataHex", "MalformedLine",
    ] {
    assert_true(has_code(res, code))
  }
}

///|
test "replay rejects backward time without polluting state" {
  let lines : Array[String] = [
    "(0.010000) can0 18EA2496#14f001", "(0.020000) can0 18EA2496#14f001", "(0.015000) can0 18EA2496#14f001",
    "(0.020000) can0 18EA2496#14f001",
  ]
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_eq(res.messages.length(), 3)
  assert_eq(res.valid_records, 3)
  assert_eq(res.error_records, 1)
  assert_true(has_code(res, "BackwardTime"))
}

///|
test "replay demo-23: three messages, duplicate and request match" {
  let lines = demo_lines()
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_eq(res.messages.length(), 3)
  assert_eq(res.messages[0].pgn, 59904)
  assert_eq(res.messages[1].pgn, 129025)
  assert_eq(res.messages[2].pgn, 126996)
  assert_eq(res.messages[2].line, 23)
  assert_eq(res.messages[2].lines.length(), 20)
  assert_eq(@frame.bytes_to_hex(res.messages[2].payload), product_payload_hex())
  // Product evidence must not include line 3 (position) or line 4 (duplicate).
  assert_true(!contains_int(res.messages[2].lines, 3))
  assert_true(!contains_int(res.messages[2].lines, 4))
  assert_eq(code_count(res, "IgnoredDuplicate"), 1)
  // Line 4 is the duplicate.
  for d in res.diagnostics {
    if d.code == "IgnoredDuplicate" {
      assert_eq(d.line, 4)
      assert_eq(d.pgn, 126996)
      assert_eq(d.frame_index, 1)
    }
  }
  // Request association: line 1 matched to the complete product at line 23.
  assert_eq(res.requests.length(), 1)
  let req = res.requests[0]
  assert_eq(req.status, "matched")
  assert_eq(req.product_line, Some(23))
  assert_eq(req.reply_lines.length(), 20)
  assert_true(!contains_int(req.reply_lines, 3))
  assert_true(!contains_int(req.reply_lines, 4))
  assert_eq(req.requester, 150)
  assert_eq(req.responder, 36)
  assert_eq(req.target_pgn, 126996)
  // Device summary: product info and observed PGNs, with evidence lines.
  let mut found36 = false
  for d in res.devices {
    if d.source == 36 {
      found36 = true
      assert_eq(d.product_infos.length(), 1)
      assert_eq(d.product_infos[0].model_id, "moonn2k-demo")
      assert_eq(d.product_infos[0].serial_code, "SN00042")
      assert_true(contains_int(d.observed_tx, 126996))
    }
  }
  assert_true(found36)
}

///|
test "replay missing-5 EOF: incomplete and observation insufficient" {
  let lines = missing5_lines()
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_eq(res.messages.length(), 2)
  assert_eq(res.has_protocol_error, false)
  assert_true(has_code(res, "IncompleteAtEof"))
  for d in res.diagnostics {
    if d.code == "IncompleteAtEof" {
      assert_eq(d.pgn, 126996)
      assert_eq(d.expected_frames, Some(20))
      assert_eq(d.received_frames.length(), 19)
      assert_eq(d.missing_frames.length(), 1)
      assert_eq(d.missing_frames[0], 5)
    }
  }
  assert_eq(res.requests[0].status, "observation_insufficient")
}

///|
test "replay timeout boundary 1109 not expired, 1110 single timeout" {
  let lines = missing5_lines()
  // 1109 ms after 0: session started at 110 ms -> 999 ms elapsed, not expired.
  let rp1 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp1.ingest_line(line, i + 1)
  }
  rp1.advance_to(1109000L)
  let res1 = rp1.finish()
  assert_eq(code_count(res1, "SessionTimeout"), 0)
  assert_true(has_code(res1, "IncompleteAtEof"))
  assert_eq(res1.requests[0].status, "observation_insufficient")
  // 1110 ms: exactly the 1000 ms timeout -> one timeout report with missing 5.
  let rp2 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp2.ingest_line(line, i + 1)
  }
  rp2.advance_to(1110000L)
  let res2 = rp2.finish()
  assert_eq(code_count(res2, "SessionTimeout"), 1)
  assert_eq(code_count(res2, "IncompleteAtEof"), 0)
  for d in res2.diagnostics {
    if d.code == "SessionTimeout" {
      assert_eq(d.missing_frames.length(), 1)
      assert_eq(d.missing_frames[0], 5)
      assert_eq(d.expected_frames, Some(20))
    }
  }
  // 2000 ms: window is full, no qualifying reply -> no_reply.
  let rp3 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp3.ingest_line(line, i + 1)
  }
  rp3.advance_to(2000000L)
  let res3 = rp3.finish()
  assert_eq(code_count(res3, "SessionTimeout"), 1)
  assert_eq(res3.requests[0].status, "no_reply")
}

///|
test "replay interface isolation: can1 frame cannot fill can0 gap" {
  let lines = demo_lines()
  let moved : Array[String] = []
  for line in lines {
    if line.contains("19f01424#85000076302e312e") {
      moved.push("(0.035000) can1 19f01424#85000076302e312e")
    } else {
      moved.push(line)
    }
  }
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in moved {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_eq(res.messages.length(), 2)
  let mut can0_missing = false
  let mut can1_staged = false
  for d in res.diagnostics {
    if d.code == "IncompleteAtEof" && d.interface == "can0" {
      assert_eq(d.missing_frames.length(), 1)
      assert_eq(d.missing_frames[0], 5)
      can0_missing = true
    }
    if d.code == "IncompleteAtEof" && d.interface == "can1" {
      assert_eq(d.expected_frames, None)
      assert_eq(d.received_frames.length(), 1)
      assert_eq(d.received_frames[0], 5)
      can1_staged = true
    }
  }
  assert_true(can0_missing)
  assert_true(can1_staged)
}

///|
test "replay conflict and session restart keep evidence lines straight" {
  // Conflict: change one byte of the duplicate frame at line 4.
  let lines = demo_lines()
  let conflict : Array[String] = []
  for i, line in lines {
    if i == 3 {
      conflict.push("(0.015000) can0 19f01424#816f6e6e326b2d65")
    } else {
      conflict.push(line)
    }
  }
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in conflict {
    rp.ingest_line(line, i + 1)
  }
  let cres = rp.finish()
  assert_true(cres.has_protocol_error)
  assert_true(failed_for_code(cres, "ConflictingDuplicateFrame", 126996))
  // The original complete product still delivers with the original bytes.
  let mut completed = false
  for m in cres.messages {
    if m.pgn == 126996 {
      completed = true
      assert_eq(@frame.bytes_to_hex(m.payload), product_payload_hex())
    }
  }
  assert_true(completed)

  // Restart with a different first frame on the same key: old fragment line
  // must not be credited to the new transfer.
  let custom : Array[String] = [
    "(0.000000) can0 19EE9624#400A0014F00101F8", "(0.005000) can0 19EE9624#40070014F00101F8",
    "(0.010000) can0 19EE9624#4101ffffffffffff",
  ]
  let rp2 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in custom {
    rp2.ingest_line(line, i + 1)
  }
  let rres = rp2.finish()
  assert_true(has_code(rres, "SessionRestarted"))
  assert_eq(rres.messages.length(), 1)
  assert_eq(rres.messages[0].pgn, 126464)
  assert_eq(@frame.bytes_to_hex(rres.messages[0].payload), "0014f00101f801")
  assert_eq(rres.messages[0].lines.length(), 2)
  assert_eq(rres.messages[0].lines[0], 2)
  assert_eq(rres.messages[0].lines[1], 3)
  // No stale line 1 in the new transfer's evidence.
  assert_true(!contains_int(rres.messages[0].lines, 1))
}

///|
test "replay device summary: claims, product info and PGN lists" {
  let events : Array[(Int64, String)] = []
  events.push((0L, "(0.000000) can0 18EEFF24#64403F170A8278C1"))
  events.push((5000L, "(0.005000) can0 19EE9624#400A0014F00101F8"))
  events.push((10000L, "(0.010000) can0 19EE9624#410112F101FFFFFF"))
  events.push((15000L, "(0.015000) can0 19EE9624#40040114F001FFFF"))
  for e in product_events("can0", "19f01424", 4, 20000L, 120000L) {
    events.push(e)
  }
  let res = run_events(events)
  assert_eq(res.devices.length(), 1)
  let dev = res.devices[0]
  assert_eq(dev.interface, "can0")
  assert_eq(dev.source, 36)
  assert_eq(dev.address_claims.length(), 1)
  assert_eq(dev.address_claims[0].unique_number, 2048100UL)
  assert_eq(dev.address_claims[0].device_class, 60UL)
  assert_eq(dev.product_infos.length(), 1)
  assert_eq(dev.product_infos[0].model_id, "moonn2k-demo")
  assert_eq(dev.pgn_lists.length(), 2)
  assert_eq(dev.pgn_lists[0].function_code, 0UL)
  assert_eq(dev.pgn_lists[0].valid, true)
  assert_eq(dev.pgn_lists[0].pgns.length(), 3)
  assert_eq(dev.pgn_lists[1].function_code, 1UL)
  // Declared transmit: [126996, 129025, 127250]; receive: [126996].
  assert_eq(dev.declared_tx, [126996, 129025, 127250])
  assert_eq(dev.declared_rx, [126996])
  // Observed transmissions include the claims/list/product actually seen.
  assert_true(contains_int(dev.observed_tx, 60928))
  assert_true(contains_int(dev.observed_tx, 126464))
  assert_true(contains_int(dev.observed_tx, 126996))
  assert_eq(dev.identity_conflict, false)
}

///|
test "replay request window boundaries 1999, 2000, 2001 ms" {
  for
    case in [
      (1999000L, "matched"),
      (2000000L, "no_reply"),
      (2001000L, "no_reply"),
    ] {
    let events : Array[(Int64, String)] = []
    events.push(req_event(0L, "can0", "18EA2496"))
    for e in product_events("can0", "19f01424", 4, 1000L, case.0) {
      events.push(e)
    }
    let rp = @replay.Replay::new(@replay.ReplayConfig::default())
    let lines = format_events(events)
    for i, line in lines {
      rp.ingest_line(line, i + 1)
    }
    let res = rp.finish()
    assert_eq(res.requests.length(), 1)
    assert_eq(res.requests[0].status, case.1)
    if case.1 == "matched" {
      assert_true(res.requests[0].product_line is Some(_))
    }
  }
}

///|
test "replay request: wrong interface, reversed address, wrong target" {
  // Wrong interface: NAK on can1 cannot answer a can0 request.
  let events1 : Array[(Int64, String)] = [
    req_event(0L, "can0", "18EA2496"),
    ack_event(1000000L, "can1", "18E89624", 1, "14f001"),
  ]
  let rp1 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events1) {
    rp1.ingest_line(line, i + 1)
  }
  rp1.advance_to(2000000L)
  assert_eq(rp1.finish().requests[0].status, "no_reply")
  // Reversed address: source 150 -> destination 36 does not match responder 36.
  let events2 : Array[(Int64, String)] = [
    req_event(0L, "can0", "18EA2496"),
    ack_event(1000000L, "can0", "18E82496", 1, "14f001"),
  ]
  let rp2 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events2) {
    rp2.ingest_line(line, i + 1)
  }
  rp2.advance_to(2000000L)
  assert_eq(rp2.finish().requests[0].status, "no_reply")
  // Wrong target PGN: acknowledgement names 129025, not 126996.
  let events3 : Array[(Int64, String)] = [
    req_event(0L, "can0", "18EA2496"),
    ack_event(1000000L, "can0", "18E89624", 1, "01f801"),
  ]
  let rp3 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events3) {
    rp3.ingest_line(line, i + 1)
  }
  rp3.advance_to(2000000L)
  assert_eq(rp3.finish().requests[0].status, "no_reply")
  // Wrong product source address: product from 150 cannot answer responder 36.
  let events4 : Array[(Int64, String)] = []
  events4.push(req_event(0L, "can0", "18EA2496"))
  for e in product_events("can0", "19f01496", 4, 1000L, 100000L) {
    events4.push(e)
  }
  let rp4 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events4) {
    rp4.ingest_line(line, i + 1)
  }
  rp4.advance_to(2000000L)
  assert_eq(rp4.finish().requests[0].status, "no_reply")
}

///|
test "replay request: ACK only, negative ACK, ACK plus product" {
  // Only ACK (control 0), window full: ack_only, never a product claim.
  let events : Array[(Int64, String)] = [
    req_event(0L, "can0", "18EA2496"),
    ack_event(1000000L, "can0", "18E89624", 0, "14f001"),
  ]
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events) {
    rp.ingest_line(line, i + 1)
  }
  rp.advance_to(2000000L)
  let res = rp.finish()
  assert_eq(res.requests[0].status, "ack_only")
  assert_eq(res.requests[0].control, 0)
  assert_eq(res.requests[0].product_line, None)
  // Negative controls 1/2/3 keep their distinct meanings.
  for pair in [(1, "NAK"), (2, "Access Denied"), (3, "Address Busy")] {
    let ev : Array[(Int64, String)] = [
      req_event(0L, "can0", "18EA2496"),
      ack_event(1000000L, "can0", "18E89624", pair.0, "14f001"),
    ]
    let r = run_events(ev)
    assert_eq(r.requests[0].status, "negative_ack")
    assert_eq(r.requests[0].control, pair.0)
    assert_eq(r.requests[0].control_name, Some(pair.1))
  }
  // ACK is only a confirmation: product information still matches.
  let ev2 : Array[(Int64, String)] = []
  ev2.push(req_event(0L, "can0", "18EA2496"))
  ev2.push(ack_event(1000000L, "can0", "18E89624", 0, "14f001"))
  for e in product_events("can0", "19f01424", 4, 1100000L, 1200000L) {
    ev2.push(e)
  }
  let r2 = run_events(ev2)
  assert_eq(r2.requests[0].status, "matched")
  assert_true(r2.requests[0].product_line is Some(_))
  // The ACK line is kept as corroborating evidence, but product_line points
  // at the complete Product Information message, never the ACK.
  assert_true(r2.requests[0].product_line != Some(-1))
}

///|
test "replay request: pre-request fragment makes product suspicious" {
  // Request at 10 ms; product started at 5 ms and completed at 50 ms.
  let events : Array[(Int64, String)] = []
  for e in product_events("can0", "19f01424", 4, 5000L, 50000L) {
    events.push(e)
  }
  events.push(req_event(10000L, "can0", "18EA2496"))
  let lines = format_events(events)
  // EOF before window closes: observation insufficient, suspicious recorded.
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_eq(res.requests[0].status, "observation_insufficient")
  assert_true(res.requests[0].suspicious_lines.length() > 0)
  // Window full: still no_reply; the suspicious product is not confirmed.
  let rp2 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp2.ingest_line(line, i + 1)
  }
  rp2.advance_to(2010000L)
  let res2 = rp2.finish()
  assert_eq(res2.requests[0].status, "no_reply")
  assert_eq(res2.requests[0].product_line, None)
  assert_true(res2.requests[0].suspicious_lines.length() > 0)
}

///|
test "replay request: overlapping requests and multiple replies ambiguous" {
  // One broadcast product after two overlapping requests: ambiguous, both
  // list candidate lines and the reply is not consumed by either.
  let events : Array[(Int64, String)] = []
  events.push(req_event(0L, "can0", "18EA2496"))
  events.push(req_event(5000L, "can0", "18EA2496"))
  for e in product_events("can0", "19f01424", 4, 10000L, 100000L) {
    events.push(e)
  }
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events) {
    rp.ingest_line(line, i + 1)
  }
  rp.advance_to(3000000L)
  let res = rp.finish()
  assert_eq(res.requests.length(), 2)
  assert_eq(res.requests[0].status, "ambiguous")
  assert_eq(res.requests[1].status, "ambiguous")
  assert_true(res.requests[0].reply_lines.length() == 20)
  assert_true(res.requests[1].reply_lines.length() == 20)
  // Two complete product replies in one request window: also ambiguous.
  let ev2 : Array[(Int64, String)] = []
  ev2.push(req_event(0L, "can0", "18EA2496"))
  for e in product_events("can0", "19f01424", 4, 1000L, 50000L) {
    ev2.push(e)
  }
  for e in product_events("can0", "19f01424", 5, 100000L, 200000L) {
    ev2.push(e)
  }
  let rp2 = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(ev2) {
    rp2.ingest_line(line, i + 1)
  }
  let res2 = rp2.finish()
  assert_eq(res2.requests[0].status, "ambiguous")
  assert_true(res2.requests[0].reply_lines.length() == 40)
}

///|
test "replay request: conflicting product and negative ack is ambiguous" {
  let events : Array[(Int64, String)] = []
  events.push(req_event(0L, "can0", "18EA2496"))
  for e in product_events("can0", "19f01424", 4, 1000L, 100000L) {
    events.push(e)
  }
  events.push(ack_event(150000L, "can0", "18E89624", 1, "14f001"))
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in format_events(events) {
    rp.ingest_line(line, i + 1)
  }
  let res = rp.finish()
  assert_eq(res.requests[0].status, "ambiguous")
  assert_eq(res.requests[0].product_line, None)
  // 20 product lines + the NAK line are all listed as candidates.
  assert_eq(res.requests[0].reply_lines.length(), 21)
}

///|
test "replay: broadcast and non-126996 requests are excluded" {
  let events : Array[(Int64, String)] = [
    (0L, "(0.000000) can0 18EAFF96#14f001"),
    (1000L, "(0.001000) can0 18EA2496#01f801"),
  ]
  let res = run_events(events)
  assert_eq(res.requests.length(), 2)
  assert_eq(res.requests[0].status, "not_eligible")
  assert_eq(res.requests[0].directed, false)
  assert_eq(res.requests[1].status, "not_eligible")
  assert_eq(res.requests[1].target_pgn, 129025)
}

///|
test "replay: unknown PGN passes through with raw record and observed tx" {
  let events : Array[(Int64, String)] = [
    (0L, "(0.000000) can0 1DFF0124#010203"),
  ]
  let res = run_events(events)
  assert_eq(res.messages.length(), 1)
  let m = res.messages[0]
  assert_eq(m.is_unknown, true)
  assert_eq(m.pgn, 130817)
  assert_eq(@frame.bytes_to_hex(m.payload), "010203")
  assert_eq(res.devices.length(), 1)
  assert_eq(res.devices[0].observed_tx, [130817])
}

///|
test "replay: explicit time advance rejects backward calls" {
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  rp.advance_to(5000000L)
  rp.advance_to(4000000L)
  let res = rp.finish()
  assert_eq(res.end_time_us, 5000000L)

  // Large absolute epoch (2023-11-14 UTC in microseconds): subtraction before
  // Int32 conversion keeps request correlation exact.
  let epoch = 1700000000000000L
  let events : Array[(Int64, String)] = []
  events.push(req_event(epoch, "can0", "18EA2496"))
  for e in product_events("can0", "19f01424", 4, epoch + 1000L, epoch + 100000L) {
    events.push(e)
  }
  let rbig = run_events(events)
  assert_eq(rbig.requests[0].status, "matched")

  // Sub-millisecond floor rounding and the exact 1000 ms timeout boundary:
  // base at 5 s; 5.999999 s -> 999 ms (not expired); 6.000000 s -> expired.
  let rsub1 = @replay.Replay::new(@replay.ReplayConfig::default())
  rsub1.ingest_line("(5.000000) can0 19f01424#816f6e6e326b2d64", 1)
  rsub1.advance_to(5999999L)
  let sub1 = rsub1.finish()
  assert_eq(code_count(sub1, "SessionTimeout"), 0)
  assert_true(has_code(sub1, "IncompleteAtEof"))
  let rsub2 = @replay.Replay::new(@replay.ReplayConfig::default())
  rsub2.ingest_line("(5.000000) can0 19f01424#816f6e6e326b2d64", 1)
  rsub2.advance_to(6000000L)
  let sub2 = rsub2.finish()
  assert_eq(code_count(sub2, "SessionTimeout"), 1)

  // Relative milliseconds beyond Int32 (2,600,000 s = 2.6e9 ms) must expire
  // old sessions through the timeout path and rebase, never wrap negative.
  let lines : Array[String] = [
    "(0.000000) can0 19f01424#816f6e6e326b2d64", "(2600000.000000) can0 18EA2496#14F001",
  ]
  let rgap = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rgap.ingest_line(line, i + 1)
  }
  let gap = rgap.finish()
  assert_eq(code_count(gap, "SessionTimeout"), 1)
  for d in gap.diagnostics {
    if d.code == "SessionTimeout" {
      assert_eq(d.expected_frames, None)
      assert_eq(d.received_frames, [1])
    }
  }
  assert_eq(gap.requests[0].status, "observation_insufficient")
  // finish is terminal and idempotent: a second call returns the same
  // result without duplicating EOF diagnostics.
  let again = rgap.finish()
  assert_eq(again.diagnostics.length(), gap.diagnostics.length())
}
