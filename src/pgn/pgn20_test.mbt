// M1/M2/M5: new PGNs, sentinel states and the variable-length 126464 list.

///|
fn assert_close(v : Double, want : Double, eps : Double) -> Unit raise {
  if v < want - eps || v > want + eps {
    fail("expected " + want.to_string() + " but got " + v.to_string())
  }
}

///|
fn assert_value_close(
  fields : Array[(String, @codec.FieldValue)],
  name : String,
  want : Double,
) -> Unit raise {
  match field_value(fields, name).physical() {
    Some(v) => assert_close(v, want, 1.0e-9)
    None => fail("field has no physical value: " + name)
  }
}

///|
fn assert_invalid_length(
  meta : @registry.PgnMetadata,
  hex : String,
  expected : Int32,
  actual : Int32,
) -> Unit raise {
  let mut caught = false
  try {
    let _ignored = decode_payload(meta, @frame.hex_to_bytes(hex))
  } catch {
    @protocol.InvalidPayloadLength(pgn~, expected=exp, actual=act) if pgn ==
      meta.pgn &&
      exp == expected &&
      act == actual => caught = true
    _ => ()
  }
  if !caught {
    fail("expected InvalidPayloadLength for PGN " + meta.pgn.to_string())
  }
}

///|
test "PGN-127245 Rudder" {
  let meta = @pgn.pgn_meta_rudder()
  let f = decode_payload(meta, @frame.hex_to_bytes("00f9e803f401ffff"))
  assert_eq(raw_of(field_value(f, "Instance")), 0UL)
  match field_value(f, "Direction Order") {
    @codec.Lookup(1UL, Some("Move to starboard")) => ()
    _ => fail("unexpected Direction Order")
  }
  assert_eq(raw_of(field_value(f, "Angle Order")), 1000UL)
  assert_value_close(f, "Angle Order", 0.1)
  assert_eq(raw_of(field_value(f, "Position")), 500UL)
  assert_value_close(f, "Position", 0.05)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("Instance", @codec.Unsigned(0UL)),
    ("Direction Order", @codec.Lookup(1UL, None)),
    ("Reserved (bits 11..16)", @codec.Bits(31UL)),
    ("Angle Order", @codec.Signed(1000L)),
    ("Position", @codec.Signed(500L)),
    ("Reserved (bits 48..64)", @codec.Bits(65535UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "00f9e803f401ffff")
  // Angle Order 0x7FFF unknown; Position 0x7FFE out of range.
  let sent = decode_payload(meta, @frame.hex_to_bytes("00f9ff7ffe7fffff"))
  assert_eq(field_value(sent, "Angle Order"), @codec.NotAvailable)
  assert_eq(field_value(sent, "Position"), @codec.OutOfRangeValue(32766UL))
  // Sentinel values round-trip through encode without collapsing to zero.
  let enc_na = r.encode_fields(meta, [
    ("Instance", @codec.Unsigned(0UL)),
    ("Direction Order", @codec.Lookup(0UL, None)),
    ("Reserved (bits 11..16)", @codec.Bits(0UL)),
    ("Angle Order", @codec.NotAvailable),
    ("Position", @codec.OutOfRangeValue(32766UL)),
    ("Reserved (bits 48..64)", @codec.Bits(0UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc_na), "0000ff7ffe7f0000")
  let sent2 = decode_payload(meta, enc_na)
  assert_eq(field_value(sent2, "Angle Order"), @codec.NotAvailable)
  assert_eq(field_value(sent2, "Position"), @codec.OutOfRangeValue(32766UL))
  let enc_rsv = r.encode_fields(meta, [
    ("Instance", @codec.Unsigned(0UL)),
    ("Direction Order", @codec.Lookup(0UL, None)),
    ("Reserved (bits 11..16)", @codec.Bits(0UL)),
    ("Angle Order", @codec.ReservedValue(32765UL)),
    ("Position", @codec.Signed(0L)),
    ("Reserved (bits 48..64)", @codec.Bits(0UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc_rsv), "0000fd7f00000000")
  let sent3 = decode_payload(meta, enc_rsv)
  assert_eq(field_value(sent3, "Angle Order"), @codec.ReservedValue(32765UL))
  assert_invalid_length(meta, "00f9e803f401ff", 8, 7)
}

///|
test "PGN-127251 Rate of Turn" {
  let meta = @pgn.pgn_meta_rate_of_turn()
  let f = decode_payload(meta, @frame.hex_to_bytes("01001efbffffffff"))
  assert_eq(raw_of(field_value(f, "SID")), 1UL)
  match field_value(f, "Rate") {
    @codec.SignedPhysical(v, res, _) => {
      assert_eq(v, -320000L)
      assert_eq(res, 3.125e-8)
    }
    _ => fail("expected SignedPhysical Rate")
  }
  assert_value_close(f, "Rate", -0.01)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("SID", @codec.Unsigned(1UL)),
    ("Rate", @codec.Signed(-320000L)),
    ("Reserved (bits 40..64)", @codec.Bits(16777215UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "01001efbffffffff")
  // raw 1 must stay 1 and not collapse to zero.
  let one = decode_payload(meta, @frame.hex_to_bytes("0101000000ffffff"))
  assert_eq(raw_of(field_value(one, "Rate")), 1UL)
  match field_value(one, "Rate").physical() {
    Some(v) => assert_close(v, 0.00000003125, 1.0e-15)
    None => fail("Rate physical missing")
  }
  let na = decode_payload(meta, @frame.hex_to_bytes("01ffffff7fffffff"))
  assert_eq(field_value(na, "Rate"), @codec.NotAvailable)
  let oor = decode_payload(meta, @frame.hex_to_bytes("01feffff7fffffff"))
  assert_eq(field_value(oor, "Rate"), @codec.OutOfRangeValue(2147483646UL))
  assert_invalid_length(meta, "01001efbff", 8, 5)
}

///|
test "PGN-127257 Attitude" {
  let meta = @pgn.pgn_meta_attitude()
  let f = decode_payload(meta, @frame.hex_to_bytes("01e8030cfefa00ff"))
  assert_eq(raw_of(field_value(f, "SID")), 1UL)
  assert_value_close(f, "Yaw", 0.1)
  assert_value_close(f, "Pitch", -0.05)
  assert_value_close(f, "Roll", 0.025)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("SID", @codec.Unsigned(1UL)),
    ("Yaw", @codec.Signed(1000L)),
    ("Pitch", @codec.Signed(-500L)),
    ("Roll", @codec.Signed(250L)),
    ("Reserved (bits 56..64)", @codec.Bits(255UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "01e8030cfefa00ff")
  // Pitch 0x7FFF unknown; Yaw and Roll keep their values.
  let na = decode_payload(meta, @frame.hex_to_bytes("01e803ff7ffa00ff"))
  assert_eq(field_value(na, "Pitch"), @codec.NotAvailable)
  assert_value_close(na, "Yaw", 0.1)
  assert_value_close(na, "Roll", 0.025)
  assert_invalid_length(meta, "01e8030cfefa00", 8, 7)
}

///|
test "PGN-127258 Magnetic Variation" {
  let meta = @pgn.pgn_meta_magnetic_variation()
  let f = decode_payload(meta, @frame.hex_to_bytes("01f0204e0cfeffff"))
  match field_value(f, "Source") {
    @codec.Lookup(0UL, Some("Manual")) => ()
    _ => fail("unexpected Magnetic Variation source")
  }
  assert_eq(raw_of(field_value(f, "Age of service")), 20000UL)
  assert_value_close(f, "Age of service", 20000.0)
  assert_eq(raw_of(field_value(f, "Variation")), 0xFFFFFFFFFFFFFE0CUL)
  assert_value_close(f, "Variation", -0.05)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("SID", @codec.Unsigned(1UL)),
    ("Source", @codec.Lookup(0UL, None)),
    ("Reserved (bits 12..16)", @codec.Bits(15UL)),
    ("Age of service", @codec.Unsigned(20000UL)),
    ("Variation", @codec.Signed(-500L)),
    ("Reserved (bits 48..64)", @codec.Bits(65535UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "01f0204e0cfeffff")
  let na = decode_payload(meta, @frame.hex_to_bytes("01f0204eff7fffff"))
  assert_eq(field_value(na, "Variation"), @codec.NotAvailable)
  // Source 14 is the declared OutOfRangeValue.
  let oor = decode_payload(meta, @frame.hex_to_bytes("01fe204e0cfeffff"))
  assert_eq(field_value(oor, "Source"), @codec.OutOfRangeValue(14UL))
  assert_invalid_length(meta, "01f0204e0cfe", 8, 6)
}

///|
test "PGN-128259 Speed" {
  let meta = @pgn.pgn_meta_speed()
  let f = decode_payload(meta, @frame.hex_to_bytes("015e01900100f0ff"))
  assert_eq(raw_of(field_value(f, "SID")), 1UL)
  assert_value_close(f, "Speed Water Referenced", 3.5)
  assert_value_close(f, "Speed Ground Referenced", 4.0)
  match field_value(f, "Speed Water Referenced Type") {
    @codec.Lookup(0UL, Some("Paddle wheel")) => ()
    _ => fail("unexpected water reference type")
  }
  assert_eq(raw_of(field_value(f, "Speed Direction")), 0UL)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("SID", @codec.Unsigned(1UL)),
    ("Speed Water Referenced", @codec.Unsigned(350UL)),
    ("Speed Ground Referenced", @codec.Unsigned(400UL)),
    ("Speed Water Referenced Type", @codec.Lookup(0UL, None)),
    ("Speed Direction", @codec.Unsigned(0UL)),
    ("Reserved (bits 52..64)", @codec.Bits(4095UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "015e01900100f0ff")
  let na = decode_payload(meta, @frame.hex_to_bytes("01ffff900100f0ff"))
  assert_eq(field_value(na, "Speed Water Referenced"), @codec.NotAvailable)
  assert_value_close(na, "Speed Ground Referenced", 4.0)
  assert_invalid_length(meta, "015e01900100f0", 8, 7)
}

///|
test "PGN-129033 Time & Date" {
  let meta = @pgn.pgn_meta_time_date()
  let f = decode_payload(meta, @frame.hex_to_bytes("204e10270000c4ff"))
  assert_eq(raw_of(field_value(f, "Date")), 20000UL)
  assert_value_close(f, "Date", 20000.0)
  assert_eq(raw_of(field_value(f, "Time")), 10000UL)
  assert_value_close(f, "Time", 1.0)
  assert_eq(raw_of(field_value(f, "Local Offset")), 0xFFFFFFFFFFFFFFC4UL)
  assert_value_close(f, "Local Offset", -3600.0)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("Date", @codec.Unsigned(20000UL)),
    ("Time", @codec.Unsigned(10000UL)),
    ("Local Offset", @codec.Signed(-60L)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "204e10270000c4ff")
  let na = decode_payload(meta, @frame.hex_to_bytes("204e10270000ff7f"))
  assert_eq(field_value(na, "Local Offset"), @codec.NotAvailable)
  assert_invalid_length(meta, "204e10270000c4", 8, 7)
}

///|
test "PGN-129283 Cross Track Error" {
  let meta = @pgn.pgn_meta_cross_track_error()
  let f = decode_payload(meta, @frame.hex_to_bytes("01302efbffffffff"))
  assert_eq(raw_of(field_value(f, "SID")), 1UL)
  match field_value(f, "XTE mode") {
    @codec.Lookup(0UL, Some("Autonomous")) => ()
    _ => fail("unexpected XTE mode")
  }
  match field_value(f, "Navigation Terminated") {
    @codec.Lookup(0UL, Some("No")) => ()
    _ => fail("unexpected Navigation Terminated")
  }
  assert_eq(raw_of(field_value(f, "XTE")), 0xFFFFFFFFFFFFFB2EUL)
  assert_value_close(f, "XTE", -12.34)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("SID", @codec.Unsigned(1UL)),
    ("XTE mode", @codec.Lookup(0UL, None)),
    ("Reserved (bits 12..14)", @codec.Bits(3UL)),
    ("Navigation Terminated", @codec.Lookup(0UL, None)),
    ("XTE", @codec.Signed(-1234L)),
    ("Reserved (bits 48..64)", @codec.Bits(65535UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "01302efbffffffff")
  let na = decode_payload(meta, @frame.hex_to_bytes("0130ffffff7fffff"))
  assert_eq(field_value(na, "XTE"), @codec.NotAvailable)
  // XTE mode 15 is UnknownValue.
  let unknown_mode = decode_payload(
    meta,
    @frame.hex_to_bytes("011f2efbffffffff"),
  )
  assert_eq(field_value(unknown_mode, "XTE mode"), @codec.NotAvailable)
  assert_invalid_length(meta, "01302efbffffff", 8, 7)
}

///|
test "PGN-129539 GNSS DOPs" {
  let meta = @pgn.pgn_meta_gnss_dops()
  let f = decode_payload(meta, @frame.hex_to_bytes("01d34b007d003200"))
  match field_value(f, "Desired Mode") {
    @codec.Lookup(3UL, Some("Auto")) => ()
    _ => fail("unexpected Desired Mode")
  }
  match field_value(f, "Actual Mode") {
    @codec.Lookup(2UL, Some("3D")) => ()
    _ => fail("unexpected Actual Mode")
  }
  assert_value_close(f, "HDOP", 0.75)
  assert_value_close(f, "VDOP", 1.25)
  assert_value_close(f, "TDOP", 0.5)
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("SID", @codec.Unsigned(1UL)),
    ("Desired Mode", @codec.Lookup(3UL, None)),
    ("Actual Mode", @codec.Lookup(2UL, None)),
    ("Reserved (bits 14..16)", @codec.Bits(3UL)),
    ("HDOP", @codec.Signed(75L)),
    ("VDOP", @codec.Signed(125L)),
    ("TDOP", @codec.Signed(50L)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "01d34b007d003200")
  // VDOP 0x7FFF unknown; HDOP/TDOP keep values.
  let na = decode_payload(meta, @frame.hex_to_bytes("01d34b00ff7f3200"))
  assert_eq(field_value(na, "VDOP"), @codec.NotAvailable)
  assert_value_close(na, "HDOP", 0.75)
  assert_value_close(na, "TDOP", 0.5)
  assert_invalid_length(meta, "01d34b007d0032", 8, 7)
}

///|
test "PGN-59392 ISO Acknowledgement" {
  let meta = @pgn.pgn_meta_iso_ack()
  let nak = decode_payload(meta, @frame.hex_to_bytes("01ffffffff14f001"))
  match field_value(nak, "Control") {
    @codec.Lookup(1UL, Some("NAK")) => ()
    _ => fail("expected NAK control")
  }
  // Group Function 255 is the declared UnknownValue sentinel.
  assert_eq(field_value(nak, "Group Function"), @codec.NotAvailable)
  assert_eq(raw_of(field_value(nak, "PGN")), 126996UL)
  let ack = decode_payload(meta, @frame.hex_to_bytes("00ffffffff14f001"))
  match field_value(ack, "Control") {
    @codec.Lookup(0UL, Some("ACK")) => ()
    _ => fail("expected ACK control")
  }
  let denied = decode_payload(meta, @frame.hex_to_bytes("02ffffffff14f001"))
  match field_value(denied, "Control") {
    @codec.Lookup(2UL, Some("Access Denied")) => ()
    _ => fail("expected Access Denied control")
  }
  let busy = decode_payload(meta, @frame.hex_to_bytes("03ffffffff14f001"))
  match field_value(busy, "Control") {
    @codec.Lookup(3UL, Some("Address Busy")) => ()
    _ => fail("expected Address Busy control")
  }
  let r = @registry.Registry::new()
  let enc = r.encode_fields(meta, [
    ("Control", @codec.Lookup(1UL, None)),
    ("Group Function", @codec.NotAvailable),
    ("Reserved (bits 16..40)", @codec.Bits(16777215UL)),
    ("PGN", @codec.Unsigned(126996UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc), "01ffffffff14f001")
  let enc2 = r.encode_fields(meta, [
    ("Control", @codec.Lookup(0UL, None)),
    ("Group Function", @codec.Unsigned(4UL)),
    ("Reserved (bits 16..40)", @codec.Bits(0UL)),
    ("PGN", @codec.Unsigned(129025UL)),
  ])
  assert_eq(@frame.bytes_to_hex(enc2), "000400000001f801")
  assert_invalid_length(meta, "01ffffffff14f0", 8, 7)
}

///|
test "PGN-127250 and 129026 reference 3 is unknown not Simulator" {
  let heading = @pgn.pgn_meta_vessel_heading()
  let hf = decode_payload(heading, @frame.hex_to_bytes("4211116400ceff03"))
  assert_eq(field_value(hf, "Reference"), @codec.NotAvailable)
  let cog = @pgn.pgn_meta_cog_sog_rapid()
  let cf = decode_payload(cog, @frame.hex_to_bytes("4d033930fa000000"))
  assert_eq(field_value(cf, "COG Reference"), @codec.NotAvailable)
}

///|
test "PGN-130306 Wind reference codes 3 and 4" {
  let meta = @pgn.pgn_meta_wind_data()
  let third = decode_payload(meta, @frame.hex_to_bytes("c852035c3d030000"))
  match field_value(third, "Reference") {
    @codec.Lookup(3UL, Some("True (boat referenced)")) => ()
    _ => fail("reference 3 must be boat-referenced true wind")
  }
  let fourth = decode_payload(meta, @frame.hex_to_bytes("c852035c3d040000"))
  match field_value(fourth, "Reference") {
    @codec.Lookup(4UL, Some("True (water referenced)")) => ()
    _ => fail("reference 4 must be water-referenced true wind")
  }
  // 7 is the declared UnknownValue sentinel; 5 is an unnamed enum value.
  let unknown = decode_payload(meta, @frame.hex_to_bytes("c852035c3d070000"))
  assert_eq(field_value(unknown, "Reference"), @codec.NotAvailable)
  let unnamed = decode_payload(meta, @frame.hex_to_bytes("c852035c3d050000"))
  assert_eq(field_value(unnamed, "Reference"), @codec.Lookup(5UL, None))
}

///|
test "PGN-126464 list layout: empty, entries, invalid codes" {
  let r = @pgn.default_registry()
  let meta = @pgn.pgn_meta_pgn_list()
  let empty = decode_payload(meta, @frame.hex_to_bytes("00"))
  match field_value(empty, "Function Code") {
    @codec.Lookup(0UL, Some("Transmit PGN list")) => ()
    _ => fail("expected transmit function code")
  }
  assert_eq(field_value(empty, "PGN list"), @codec.PgnList([]))
  let one = decode_payload(meta, @frame.hex_to_bytes("0114f001"))
  match field_value(one, "Function Code") {
    @codec.Lookup(1UL, Some("Receive PGN list")) => ()
    _ => fail("expected receive function code")
  }
  assert_eq(field_value(one, "PGN list"), @codec.PgnList([126996UL]))
  // Unknown PGN id 0xFFFFFF is preserved in order.
  let multi = decode_payload(meta, @frame.hex_to_bytes("0014f00101f801ffffff"))
  assert_eq(
    field_value(multi, "PGN list"),
    @codec.PgnList([126996UL, 129025UL, 16777215UL]),
  )
  // Unknown function code keeps the raw code and still lists entries.
  let invalid = decode_payload(meta, @frame.hex_to_bytes("0214f001"))
  assert_eq(field_value(invalid, "Function Code"), @codec.Lookup(2UL, None))
  // Function code 255 is the declared UnknownValue sentinel.
  let unknown = decode_payload(meta, @frame.hex_to_bytes("ff"))
  assert_eq(field_value(unknown, "Function Code"), @codec.NotAvailable)
  // Residual tail (1 or 2 bytes) fails with InvalidPgnList.
  for bad in ["0000", "0014F0"] {
    let mut failed = false
    try {
      let _ignored = decode_payload(meta, @frame.hex_to_bytes(bad))
    } catch {
      @protocol.InvalidPgnList(..) => failed = true
      _ => ()
    }
    assert_true(failed)
  }
  let _ = r
}

///|
test "PGN-126464 encode: n=0,1,3 and 74; n=75 rejected" {
  let r = @registry.Registry::new()
  let meta = @pgn.pgn_meta_pgn_list()
  let e0 = r.encode_fields(meta, [
    ("Function Code", @codec.Lookup(0UL, None)),
    ("PGN list", @codec.PgnList([])),
  ])
  assert_eq(@frame.bytes_to_hex(e0), "00")
  let e3 = r.encode_fields(meta, [
    ("Function Code", @codec.Lookup(1UL, None)),
    ("PGN list", @codec.PgnList([126996UL, 129025UL, 127250UL])),
  ])
  assert_eq(@frame.bytes_to_hex(e3), "0114f00101f80112f101")
  let entries : Array[UInt64] = []
  for i in 0..<74 {
    entries.push((i + 1).to_uint64())
  }
  let e74 = r.encode_fields(meta, [
    ("Function Code", @codec.Lookup(0UL, None)),
    ("PGN list", @codec.PgnList(entries)),
  ])
  assert_eq(e74.length(), 223)
  let dec = decode_payload(meta, e74)
  assert_eq(field_value(dec, "PGN list"), @codec.PgnList(entries))
  let too_many : Array[UInt64] = []
  for i in 0..<75 {
    too_many.push((i + 1).to_uint64())
  }
  let mut failed = false
  try {
    let _ignored = r.encode_fields(meta, [
      ("Function Code", @codec.Lookup(0UL, None)),
      ("PGN list", @codec.PgnList(too_many)),
    ])
  } catch {
    @protocol.InvalidPgnList(..) => failed = true
    _ => ()
  }
  assert_true(failed)
  let mut bad_entry = false
  try {
    let _ignored = r.encode_fields(meta, [
      ("Function Code", @codec.Lookup(0UL, None)),
      ("PGN list", @codec.PgnList([16777216UL])),
    ])
  } catch {
    @protocol.InvalidFieldValue(pgn=126464, ..) => bad_entry = true
    _ => ()
  }
  assert_true(bad_entry)
}

///|
test "PGN-126464 short Fast Packet routes: 1, 4, 7 bytes" {
  let meta = @pgn.pgn_meta_pgn_list()
  let reg = @pgn.default_registry()
  let id = meta.make_can_id(source=36, destination=Some(150))
  // 1-byte empty list at declared length 1.
  let p1 = @frame.hex_to_bytes("00")
  let frames1 = @fast_packet.segment(id, p1, 0)
  assert_eq(frames1.length(), 1)
  // 4-byte list: function code 1 + one PGN.
  let p4 = @frame.hex_to_bytes("0114f001")
  let frames4 = @fast_packet.segment(id, p4, 0)
  assert_eq(frames4.length(), 1)
  // 7-byte list: function code 0 + two PGNs -> first frame 6 + one later byte.
  let p7 = @frame.hex_to_bytes("0014f00101f801")
  let frames7 = @fast_packet.segment(id, p7, 0)
  assert_eq(frames7.length(), 2)
  for case in [(p1, frames1), (p4, frames4), (p7, frames7)] {
    let re = @fast_packet.FastPacketReassembler::new(
      @fast_packet.ReassemblyConfig::default(),
    )
    let mut got : @message.Message? = None
    let mut now = 0
    for fr in case.1 {
      now = now + 1
      match re.ingest(fr, now) {
        @fast_packet.Completed(m) => got = Some(m)
        @fast_packet.Accepted(_) => ()
        _ => fail("unexpected reassembly event for short 126464")
      }
    }
    match got {
      Some(m) => {
        assert_eq(m.transport, @message.FastPacket)
        assert_eq(@frame.bytes_to_hex(m.payload), @frame.bytes_to_hex(case.0))
        match reg.decode(m) {
          Known(pgn=126464, ..) => ()
          _ => fail("126464 should decode")
        }
      }
      None => fail("short 126464 transfer did not complete")
    }
  }
}

///|
test "Fast Packet generic boundaries 8,9,13,14,222,223,224" {
  let id = @identifier.CanId::from_raw(0x19F50324U)
  // 8 bytes belongs to the single-frame path for ordinary PGNs.
  let mut too_short = false
  try {
    let _ignored = @fast_packet.segment(
      id,
      Bytes::makei(8, fn(_i) { b'\x00' }),
      0,
    )
  } catch {
    @protocol.InvalidFastPacketLength(..) => too_short = true
    _ => ()
  }
  assert_true(too_short)
  assert_eq(@fast_packet.frame_count_for(9), 2)
  assert_eq(@fast_packet.frame_count_for(13), 2)
  assert_eq(@fast_packet.frame_count_for(14), 3)
  assert_eq(@fast_packet.frame_count_for(222), 32)
  assert_eq(@fast_packet.frame_count_for(223), 32)
  let f223 = @fast_packet.segment(
    id,
    Bytes::makei(223, fn(i) { (i & 0xFF).to_byte() }),
    0,
  )
  assert_eq(f223.length(), 32)
  let mut too_long = false
  try {
    let _ignored = @fast_packet.segment(
      id,
      Bytes::makei(224, fn(_i) { b'\x00' }),
      0,
    )
  } catch {
    @protocol.PayloadTooLarge(..) => too_long = true
    _ => ()
  }
  assert_true(too_long)
}
