///|
test "typed field values cannot turn invalid data into an ISO request" {
  let r = @pgn.default_registry()
  let m = r.lookup(59904).unwrap()
  for
    bad in [
      @codec.Text("ABC"),
      @codec.Bytes(b"abc"),
      @codec.NotAvailable,
      @codec.OutOfRangeValue(0UL),
      @codec.ReservedValue(42UL),
      @codec.Signed(-1L),
    ] {
    let mut rejected = false
    try {
      let _ = r.encode_fields(m, [("PGN requested", bad)])
    } catch {
      @protocol.InvalidFieldValue(pgn=59904, field="PGN requested", ..) =>
        rejected = true
      _ => ()
    }
    assert_true(rejected)
  }
}

///|
test "typed sentinel values must match the declared wire codes" {
  let r = @pgn.default_registry()
  let m = r.lookup(126464).unwrap()
  for
    bad in [
      @codec.OutOfRangeValue(0UL),
      @codec.ReservedValue(1UL),
      @codec.OutOfRangeValue(253UL),
    ] {
    let mut rejected = false
    try {
      let _ = r.encode_fields(m, [
        ("Function Code", bad),
        ("PGN list", @codec.PgnList([])),
      ])
    } catch {
      @protocol.InvalidFieldValue(pgn=126464, field="Function Code", ..) =>
        rejected = true
      _ => ()
    }
    assert_true(rejected)
  }
}
