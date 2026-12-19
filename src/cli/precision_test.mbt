///|
test "known payload length errors include the PGN and layout length" {
  let r = @cli.run([
    "decode", "--pgn", "129025", "--hex", "000000000000000000", "--json",
  ])
  assert_eq(r.exit_code(), 4)
  assert_true(r.stderr().contains("\"pgn\":\"129025\""))
  assert_true(r.stderr().contains("\"expected\":\"8\""))
  assert_true(r.stderr().contains("\"actual\":\"9\""))
}

///|
test "large depth uses the declared decimal resolution without binary noise" {
  let r = @cli.run([
    "decode", "--pgn", "128267", "--hex", "01fbffffff000000", "--json",
  ])
  assert_eq(r.exit_code(), 0)
  assert_true(r.stdout().contains("\"value\":42949672.91}"))
}

///|
test "JSON escapes all control characters" {
  assert_eq(@cli.json_string("a\u{0001}b\tc\r"), "\"a\\u0001b\\tc\\r\"")
}

///|
test "invalid PGNs cannot silently select a different decoder" {
  for pgn in ["59905", "4295027200", "-"] {
    let r = @cli.run(["decode", "--pgn", pgn, "--hex", "14f001", "--json"])
    assert_eq(r.exit_code(), 3)
  }
}
