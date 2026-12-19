// CLI tests for strict M1 behavior, 126464 output and replay exit codes.

///|
test "CLI strict payload length and decode-frame transport rules" {
  // 59904 expects exactly 3 bytes; 8 bytes must be rejected with context.
  let extra_59904 = @cli.run([
    "decode-frame", "--id", "0x18EA2496", "--data", "14f001ffffffffff", "--json",
  ])
  assert_eq(extra_59904.exit_code(), @cli.EXIT_PROTOCOL)
  assert_eq(extra_59904.stdout(), "")
  assert_true(
    extra_59904.stderr().contains("\"code\":\"InvalidPayloadLength\""),
  )
  assert_true(extra_59904.stderr().contains("\"expected\":\"3\""))
  assert_true(extra_59904.stderr().contains("\"actual\":\"8\""))
  // 129025 is a single-frame PGN; 9 bytes must not be auto-classified as
  // Fast Packet.
  let extra_129025 = @cli.run([
    "decode-frame", "--id", "0x19F80196", "--data", "40a13120fa0cfbf900", "--json",
  ])
  assert_eq(extra_129025.exit_code(), @cli.EXIT_PROTOCOL)
  assert_true(extra_129025.stderr().contains("\"code\":\"InvalidFrameLength\""))
}

///|
test "CLI numeric precision and signed raw fields" {
  let pos = @cli.run([
    "decode-frame", "--id", "0x19F80196", "--data", "40a13120fa0cfbf9", "--json",
  ])
  assert_eq(pos.exit_code(), @cli.EXIT_OK)
  assert_true(
    pos
    .stdout()
    .contains("\"Longitude\":{\"raw\":-100987654,\"value\":-10.0987654}"),
  )
  assert_true(
    pos
    .stdout()
    .contains(
      "\"raw_fields\":{\"Latitude\":540123456,\"Longitude\":-100987654}",
    ),
  )
  let rate = @cli.run([
    "decode-frame", "--id", "0x09F11324", "--data", "0101000000ffffff", "--json",
  ])
  assert_eq(rate.exit_code(), @cli.EXIT_OK)
  assert_true(
    rate.stdout().contains("\"Rate\":{\"raw\":1,\"value\":0.00000003125}"),
  )
  assert_true(rate.stdout().contains("\"raw_fields\":{\"SID\":1,\"Rate\":1"))
}

///|
test "CLI enum fixes: reference 3/4 and removed Simulator" {
  let heading = @cli.run([
    "decode-frame", "--id", "0x19F11296", "--data", "4211116400ceff03", "--json",
  ])
  assert_eq(heading.exit_code(), @cli.EXIT_OK)
  assert_true(
    heading.stdout().contains("\"Reference\":{\"value\":\"NotAvailable\"}"),
  )
  assert_true(!heading.stdout().contains("Simulator"))
  let wind3 = @cli.run([
    "decode", "--pgn", "130306", "--hex", "c852035c3d030000", "--json",
  ])
  assert_true(wind3.stdout().contains("\"name\":\"True (boat referenced)\""))
  let wind4 = @cli.run([
    "decode", "--pgn", "130306", "--hex", "c852035c3d040000", "--json",
  ])
  assert_true(wind4.stdout().contains("\"name\":\"True (water referenced)\""))
}

///|
test "CLI 59392 and 126464 decode output" {
  let ack = @cli.run([
    "decode-frame", "--id", "0x18E89624", "--data", "01FFFFFFFF14F001", "--json",
  ])
  assert_eq(ack.exit_code(), @cli.EXIT_OK)
  assert_true(ack.stdout().contains("\"pgn\":59392"))
  assert_true(ack.stdout().contains("\"name\":\"ISO Acknowledgement\""))
  assert_true(ack.stdout().contains("\"Control\":{\"raw\":1,\"name\":\"NAK\"}"))
  assert_true(ack.stdout().contains("\"raw\":126996"))
  let list = @cli.run([
    "decode", "--pgn", "126464", "--hex", "0014F00101F80112F101", "--json",
  ])
  assert_eq(list.exit_code(), @cli.EXIT_OK)
  assert_true(list.stdout().contains("\"transport\":\"fast-packet\""))
  assert_true(
    list.stdout().contains("\"PGN list\":{\"pgns\":[126996,129025,127250]}"),
  )
  let empty = @cli.run(["decode", "--pgn", "126464", "--hex", "00", "--json"])
  assert_true(empty.stdout().contains("\"pgns\":[]"))
  let bad = @cli.run(["decode", "--pgn", "126464", "--hex", "0000", "--json"])
  assert_eq(bad.exit_code(), @cli.EXIT_PROTOCOL)
  assert_true(bad.stderr().contains("\"code\":\"InvalidPgnList\""))
}

///|
test "CLI replay usage and native-adapter error" {
  let missing = @cli.run(["replay", "--json"])
  assert_eq(missing.exit_code(), @cli.EXIT_USAGE)
  assert_true(missing.stderr().contains("\"code\":\"UsageError\""))
  let no_adapter = @cli.run(["replay", "--file", "x.log", "--json"])
  assert_eq(no_adapter.exit_code(), @cli.EXIT_INPUT)
  assert_true(no_adapter.stderr().contains("\"code\":\"FileUnavailable\""))
  let missing_file = @cli.run_replay_missing_file([
    "replay", "--file", "does-not-exist.log",
  ])
  assert_eq(missing_file.exit_code(), @cli.EXIT_INPUT)
  assert_true(missing_file.stderr().contains("\"code\":\"FileError\""))
}

///|
test "CLI replay negative ack JSON" {
  let lines : Array[String] = [
    "(0.000000) can0 18EA2496#14F001", "(0.010000) can0 18E89624#01FFFFFFFF14F001",
  ]
  let out = @cli.run_replay_lines(
    ["replay", "--file", "x.log", "--json"],
    lines,
  )
  assert_eq(out.exit_code(), @cli.EXIT_OK)
  assert_eq(out.stderr(), "")
  assert_true(out.stdout().contains("\"ok\":true"))
  assert_true(out.stdout().contains("\"status\":\"negative_ack\""))
  assert_true(out.stdout().contains("\"control_name\":\"NAK\""))
  assert_true(out.stdout().contains("\"pgn\":59392"))
  assert_true(out.stdout().contains("\"messages\":["))
}

///|
test "CLI replay format error keeps processed data and exits 3" {
  let lines : Array[String] = [
    "(0.000000) can0 123#1122", "(0.000000) can0 18EA2496#14F01", "(0.000010) can0 18EA2496#14f001",
  ]
  let out = @cli.run_replay_lines(
    ["replay", "--file", "x.log", "--json"],
    lines,
  )
  assert_eq(out.exit_code(), @cli.EXIT_INPUT)
  assert_eq(out.stderr(), "")
  assert_true(out.stdout().contains("\"ok\":false"))
  assert_true(out.stdout().contains("\"code\":\"ReplayFormatErrors\""))
  assert_true(out.stdout().contains("\"pgn\":59904"))
  assert_true(out.stdout().contains("\"code\":\"StandardFrame\""))
  assert_true(out.stdout().contains("\"code\":\"OddNibbles\""))
}

///|
test "CLI replay protocol error exits 4 and keeps diagnostics" {
  // 127250 with a 7-byte payload: known PGN length violation.
  let lines : Array[String] = ["(0.000000) can0 19F11296#4211116400CEFF"]
  let out = @cli.run_replay_lines(
    ["replay", "--file", "x.log", "--json"],
    lines,
  )
  assert_eq(out.exit_code(), @cli.EXIT_PROTOCOL)
  assert_true(out.stdout().contains("\"ok\":false"))
  assert_true(out.stdout().contains("\"code\":\"ReplayProtocolErrors\""))
  assert_true(
    out.stdout().contains("\"error\":{\"code\":\"InvalidPayloadLength\""),
  )
}

///|
test "CLI help lists replay" {
  let out = @cli.run(["help"])
  assert_true(out.stdout().contains("replay --file"))
}

///|
test "CLI decode-frame rejects non-classic frame data even for unknown PGN" {
  // Nine data bytes can never be one classic CAN frame, even for unknown PGNs.
  let nine = @cli.run([
    "decode-frame", "--id", "0x1DFF0124", "--data", "010203040506070809", "--json",
  ])
  assert_eq(nine.exit_code(), @cli.EXIT_PROTOCOL)
  assert_true(nine.stderr().contains("\"code\":\"InvalidFrameLength\""))
  assert_true(nine.stderr().contains("0..8 data bytes"))
  // A Fast Packet PGN needs reassembly; one frame is not a complete message.
  let fast = @cli.run([
    "decode-frame", "--id", "0x19EE9624", "--data", "0014F00101F801", "--json",
  ])
  assert_eq(fast.exit_code(), @cli.EXIT_PROTOCOL)
  assert_true(fast.stderr().contains("Fast Packet"))
  // Unknown PGN within 8 bytes still passes through untouched.
  let ok = @cli.run([
    "decode-frame", "--id", "0x1DFF0124", "--data", "010203", "--json",
  ])
  assert_eq(ok.exit_code(), @cli.EXIT_OK)
  assert_true(ok.stdout().contains("\"unknown\":true"))
  // The complete reassembled 126464 payload still decodes through `decode`.
  let list = @cli.run([
    "decode", "--pgn", "126464", "--hex", "0014F00101F80112F101", "--json",
  ])
  assert_eq(list.exit_code(), @cli.EXIT_OK)
}
