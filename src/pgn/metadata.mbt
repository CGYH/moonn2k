// PGN metadata: the 20-PGN support set.
//
// Every field layout below is pinned to canboat/canboat@6ce848c6048ae81414c90dd3cee57699f98c6738
// (docs/canboat.json, SchemaVersion 2.8.0). Bit offsets, lengths, signedness,
// resolutions, field names, lookups and the UnknownValue / OutOfRangeValue /
// ReservedValue sentinels are reproduced from that file; see
// fixtures/pgn-vectors.json, fixtures/replay/ and THIRD_PARTY.md.

///|
pub const PGN_ISO_ACK : Int32 = 59392

///|
pub const PGN_ISO_REQUEST : Int32 = 59904

///|
pub const PGN_ISO_ADDRESS_CLAIM : Int32 = 60928

///|
pub const PGN_PGN_LIST : Int32 = 126464

///|
pub const PGN_SYSTEM_TIME : Int32 = 126992

///|
pub const PGN_HEARTBEAT : Int32 = 126993

///|
pub const PGN_PRODUCT_INFO : Int32 = 126996

///|
pub const PGN_RUDDER : Int32 = 127245

///|
pub const PGN_VESSEL_HEADING : Int32 = 127250

///|
pub const PGN_RATE_OF_TURN : Int32 = 127251

///|
pub const PGN_ATTITUDE : Int32 = 127257

///|
pub const PGN_MAGNETIC_VARIATION : Int32 = 127258

///|
pub const PGN_SPEED : Int32 = 128259

///|
pub const PGN_WATER_DEPTH : Int32 = 128267

///|
pub const PGN_POSITION_RAPID : Int32 = 129025

///|
pub const PGN_COG_SOG_RAPID : Int32 = 129026

///|
pub const PGN_TIME_DATE : Int32 = 129033

///|
pub const PGN_CROSS_TRACK_ERROR : Int32 = 129283

///|
pub const PGN_GNSS_DOPS : Int32 = 129539

///|
pub const PGN_WIND_DATA : Int32 = 130306

///|
/// Build one metadata field from the pinned layout description.
fn mkfield(
  name : String,
  field_type : @registry.FieldType,
  off : Int32,
  bits : Int32,
  res~ : Double? = None,
  unit~ : String? = None,
  unknown~ : UInt64? = None,
  out_of_range~ : UInt64? = None,
  reserved~ : UInt64? = None,
  lookup~ : Array[(UInt64, String)] = [],
) -> @registry.PgnField {
  {
    name,
    field_type,
    bit_offset: off,
    bit_length: bits,
    resolution: res,
    offset: None,
    unit,
    unknown_raw: unknown,
    out_of_range_raw: out_of_range,
    reserved_raw: reserved,
    lookup,
  }
}

///|
/// Unsigned numeric field helper.
fn uf(
  name : String,
  off : Int32,
  bits : Int32,
  res~ : Double? = None,
  unit~ : String? = None,
  unknown~ : UInt64? = None,
  out_of_range~ : UInt64? = None,
  reserved~ : UInt64? = None,
) -> @registry.PgnField {
  mkfield(
    name,
    @registry.Unsigned,
    off,
    bits,
    res~,
    unit~,
    unknown~,
    out_of_range~,
    reserved~,
  )
}

///|
/// Two's-complement signed numeric field helper.
fn sf(
  name : String,
  off : Int32,
  bits : Int32,
  res~ : Double? = None,
  unit~ : String? = None,
  unknown~ : UInt64? = None,
  out_of_range~ : UInt64? = None,
  reserved~ : UInt64? = None,
) -> @registry.PgnField {
  mkfield(
    name,
    @registry.Signed,
    off,
    bits,
    res~,
    unit~,
    unknown~,
    out_of_range~,
    reserved~,
  )
}

///|
/// Lookup/enum field helper.
fn lf(
  name : String,
  off : Int32,
  bits : Int32,
  table : Array[(UInt64, String)],
  unknown~ : UInt64? = None,
  out_of_range~ : UInt64? = None,
  reserved~ : UInt64? = None,
) -> @registry.PgnField {
  mkfield(
    name,
    @registry.Lookup,
    off,
    bits,
    unknown~,
    out_of_range~,
    reserved~,
    lookup=table,
  )
}

///|
/// Bit-field (flags/reserved) helper: raw bits only.
fn bf(name : String, off : Int32, bits : Int32) -> @registry.PgnField {
  mkfield(name, @registry.BitField, off, bits)
}

///|
/// Fixed-width printable ASCII text field helper.
fn tf(name : String, off : Int32, bits : Int32) -> @registry.PgnField {
  mkfield(name, @registry.Text, off, bits)
}

///|
/// Variable repeating PGN list field (PGN 126464).
fn plist(name : String, off : Int32) -> @registry.PgnField {
  mkfield(name, @registry.PgnList, off, -1)
}

///|
/// PGN 59392 ISO Acknowledgement: Control (ACK / NAK / Access Denied /
/// Address Busy), Group Function, Reserved and the 24-bit target PGN.
pub fn pgn_meta_iso_ack() -> @registry.PgnMetadata {
  {
    pgn: PGN_ISO_ACK,
    name: "ISO Acknowledgement",
    transport: SingleFrame,
    default_priority: 6,
    length: 8,
    fields: [
      lf(
        "Control",
        0,
        8,
        lookup_iso_control(),
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf(
        "Group Function",
        8,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      bf("Reserved (bits 16..40)", 16, 24),
      uf("PGN", 40, 24),
    ],
  }
}

///|
/// PGN 59904 ISO Request: one 24-bit PGN field (canboat Length 3).
pub fn pgn_meta_iso_request() -> @registry.PgnMetadata {
  {
    pgn: PGN_ISO_REQUEST,
    name: "ISO Request",
    transport: SingleFrame,
    default_priority: 6,
    length: 3,
    fields: [uf("PGN requested", 0, 24)],
  }
}

///|
/// PGN 60928 ISO Address Claim: 64-bit NAME bit field (canboat Length 8).
pub fn pgn_meta_iso_address_claim() -> @registry.PgnMetadata {
  {
    pgn: PGN_ISO_ADDRESS_CLAIM,
    name: "ISO Address Claim",
    transport: SingleFrame,
    default_priority: 6,
    length: 8,
    fields: [
      uf(
        "Unique Number",
        0,
        21,
        unknown=Some(2097151UL),
        out_of_range=Some(2097150UL),
        reserved=Some(2097149UL),
      ),
      lf(
        "Manufacturer Code",
        21,
        11,
        lookup_manufacturer_code(),
        unknown=Some(2047UL),
        out_of_range=Some(2046UL),
        reserved=Some(2045UL),
      ),
      uf("Device Instance Lower", 32, 3),
      uf("Device Instance Upper", 35, 5),
      uf(
        "Device Function",
        40,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      bf("Spare", 48, 1),
      lf(
        "Device Class",
        49,
        7,
        lookup_device_class(),
        unknown=Some(127UL),
        out_of_range=Some(126UL),
      ),
      uf("System Instance", 56, 4, unknown=Some(15UL), out_of_range=Some(14UL)),
      lf("Industry Group", 60, 3, lookup_industry_code(), unknown=Some(7UL)),
      lf("Arbitrary address capable", 63, 1, lookup_yes_no_1bit()),
    ],
  }
}

///|
/// PGN 126464 PGN List (Transmit and Receive): one Function Code byte plus
/// n little-endian 24-bit PGN entries, 0 <= n <= 74, variable length.
pub fn pgn_meta_pgn_list() -> @registry.PgnMetadata {
  {
    pgn: PGN_PGN_LIST,
    name: "PGN List (Transmit and Receive)",
    transport: FastPacket,
    default_priority: 6,
    length: -1,
    fields: [
      lf(
        "Function Code",
        0,
        8,
        lookup_pgn_list_function(),
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      plist("PGN list", 8),
    ],
  }
}

///|
/// PGN 126992 System Time (canboat Length 8).
pub fn pgn_meta_system_time() -> @registry.PgnMetadata {
  {
    pgn: PGN_SYSTEM_TIME,
    name: "System Time",
    transport: SingleFrame,
    default_priority: 3,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf(
        "Source",
        8,
        4,
        lookup_system_time(),
        unknown=Some(15UL),
        out_of_range=Some(14UL),
      ),
      bf("Reserved (bits 12..16)", 12, 4),
      uf(
        "Date",
        16,
        16,
        res=Some(1.0),
        unit=Some("d"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "Time",
        32,
        32,
        res=Some(0.0001),
        unit=Some("s"),
        unknown=Some(4294967295UL),
        out_of_range=Some(4294967294UL),
        reserved=Some(4294967293UL),
      ),
    ],
  }
}

///|
/// PGN 126993 Heartbeat (canboat Length 8).
pub fn pgn_meta_heartbeat() -> @registry.PgnMetadata {
  {
    pgn: PGN_HEARTBEAT,
    name: "Heartbeat",
    transport: SingleFrame,
    default_priority: 7,
    length: 8,
    fields: [
      uf(
        "Data transmit offset",
        0,
        16,
        res=Some(0.001),
        unit=Some("s"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "Sequence Counter",
        16,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf(
        "Controller 1 State",
        24,
        2,
        lookup_controller_state(),
        unknown=Some(3UL),
      ),
      lf(
        "Controller 2 State",
        26,
        2,
        lookup_controller_state(),
        unknown=Some(3UL),
      ),
      lf(
        "Equipment Status",
        28,
        2,
        lookup_equipment_status(),
        unknown=Some(3UL),
      ),
      bf("Reserved (bits 30..64)", 30, 34),
    ],
  }
}

///|
/// PGN 126996 Product Information (canboat Length 134, Fast Packet).
pub fn pgn_meta_product_info() -> @registry.PgnMetadata {
  {
    pgn: PGN_PRODUCT_INFO,
    name: "Product Information",
    transport: FastPacket,
    default_priority: 6,
    length: 134,
    fields: [
      uf(
        "NMEA 2000 Version",
        0,
        16,
        res=Some(0.001),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "Product Code",
        16,
        16,
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      tf("Model ID", 32, 256),
      tf("Software Version Code", 288, 256),
      tf("Model Version", 544, 256),
      tf("Model Serial Code", 800, 256),
      lf(
        "Certification Level",
        1056,
        8,
        lookup_certification_level(),
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf(
        "Load Equivalency",
        1064,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
    ],
  }
}

///|
/// PGN 127245 Rudder (canboat Length 8).
pub fn pgn_meta_rudder() -> @registry.PgnMetadata {
  {
    pgn: PGN_RUDDER,
    name: "Rudder",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      uf(
        "Instance",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf("Direction Order", 8, 3, lookup_direction_rudder(), unknown=Some(7UL)),
      bf("Reserved (bits 11..16)", 11, 5),
      sf(
        "Angle Order",
        16,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      sf(
        "Position",
        32,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      bf("Reserved (bits 48..64)", 48, 16),
    ],
  }
}

///|
/// PGN 127250 Vessel Heading (canboat Length 8).
pub fn pgn_meta_vessel_heading() -> @registry.PgnMetadata {
  {
    pgn: PGN_VESSEL_HEADING,
    name: "Vessel Heading",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf(
        "Heading",
        8,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      sf(
        "Deviation",
        24,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      sf(
        "Variation",
        40,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      lf("Reference", 56, 2, lookup_direction_reference(), unknown=Some(3UL)),
      bf("Reserved (bits 58..64)", 58, 6),
    ],
  }
}

///|
/// PGN 127251 Rate of Turn (canboat Length 8).
pub fn pgn_meta_rate_of_turn() -> @registry.PgnMetadata {
  {
    pgn: PGN_RATE_OF_TURN,
    name: "Rate of Turn",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      sf(
        "Rate",
        8,
        32,
        res=Some(3.125e-08),
        unit=Some("rad/s"),
        unknown=Some(2147483647UL),
        out_of_range=Some(2147483646UL),
        reserved=Some(2147483645UL),
      ),
      bf("Reserved (bits 40..64)", 40, 24),
    ],
  }
}

///|
/// PGN 127257 Attitude (canboat Length 8).
pub fn pgn_meta_attitude() -> @registry.PgnMetadata {
  {
    pgn: PGN_ATTITUDE,
    name: "Attitude",
    transport: SingleFrame,
    default_priority: 3,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      sf(
        "Yaw",
        8,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      sf(
        "Pitch",
        24,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      sf(
        "Roll",
        40,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      bf("Reserved (bits 56..64)", 56, 8),
    ],
  }
}

///|
/// PGN 127258 Magnetic Variation (canboat Length 8; upstream MinLength 6,
/// this project accepts only the complete 8-byte layout).
pub fn pgn_meta_magnetic_variation() -> @registry.PgnMetadata {
  {
    pgn: PGN_MAGNETIC_VARIATION,
    name: "Magnetic Variation",
    transport: SingleFrame,
    default_priority: 7,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf(
        "Source",
        8,
        4,
        lookup_magnetic_variation(),
        unknown=Some(15UL),
        out_of_range=Some(14UL),
      ),
      bf("Reserved (bits 12..16)", 12, 4),
      uf(
        "Age of service",
        16,
        16,
        res=Some(1.0),
        unit=Some("d"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      sf(
        "Variation",
        32,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      bf("Reserved (bits 48..64)", 48, 16),
    ],
  }
}

///|
/// PGN 128259 Speed (canboat Length 8).
pub fn pgn_meta_speed() -> @registry.PgnMetadata {
  {
    pgn: PGN_SPEED,
    name: "Speed",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf(
        "Speed Water Referenced",
        8,
        16,
        res=Some(0.01),
        unit=Some("m/s"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "Speed Ground Referenced",
        24,
        16,
        res=Some(0.01),
        unit=Some("m/s"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      lf(
        "Speed Water Referenced Type",
        40,
        8,
        lookup_water_reference(),
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf("Speed Direction", 48, 4, unknown=Some(15UL), out_of_range=Some(14UL)),
      bf("Reserved (bits 52..64)", 52, 12),
    ],
  }
}

///|
/// PGN 128267 Water Depth (canboat Length 8): 32-bit depth, signed offset.
pub fn pgn_meta_water_depth() -> @registry.PgnMetadata {
  {
    pgn: PGN_WATER_DEPTH,
    name: "Water Depth",
    transport: SingleFrame,
    default_priority: 3,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf(
        "Depth",
        8,
        32,
        res=Some(0.01),
        unit=Some("m"),
        unknown=Some(4294967295UL),
        out_of_range=Some(4294967294UL),
        reserved=Some(4294967293UL),
      ),
      sf(
        "Offset",
        40,
        16,
        res=Some(0.001),
        unit=Some("m"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      uf(
        "Range",
        56,
        8,
        res=Some(10.0),
        unit=Some("m"),
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
    ],
  }
}

///|
/// PGN 129025 Position, Rapid Update (canboat Length 8).
pub fn pgn_meta_position_rapid() -> @registry.PgnMetadata {
  {
    pgn: PGN_POSITION_RAPID,
    name: "Position, Rapid Update",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      sf(
        "Latitude",
        0,
        32,
        res=Some(0.0000001),
        unit=Some("deg"),
        unknown=Some(2147483647UL),
        out_of_range=Some(2147483646UL),
        reserved=Some(2147483645UL),
      ),
      sf(
        "Longitude",
        32,
        32,
        res=Some(0.0000001),
        unit=Some("deg"),
        unknown=Some(2147483647UL),
        out_of_range=Some(2147483646UL),
        reserved=Some(2147483645UL),
      ),
    ],
  }
}

///|
/// PGN 129026 COG & SOG, Rapid Update (canboat Length 8).
pub fn pgn_meta_cog_sog_rapid() -> @registry.PgnMetadata {
  {
    pgn: PGN_COG_SOG_RAPID,
    name: "COG & SOG, Rapid Update",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf("COG Reference", 8, 2, lookup_direction_reference(), unknown=Some(3UL)),
      bf("Reserved (bits 10..16)", 10, 6),
      uf(
        "COG",
        16,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "SOG",
        32,
        16,
        res=Some(0.01),
        unit=Some("m/s"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      bf("Reserved (bits 48..64)", 48, 16),
    ],
  }
}

///|
/// PGN 129033 Time & Date (canboat Length 8).
pub fn pgn_meta_time_date() -> @registry.PgnMetadata {
  {
    pgn: PGN_TIME_DATE,
    name: "Time & Date",
    transport: SingleFrame,
    default_priority: 3,
    length: 8,
    fields: [
      uf(
        "Date",
        0,
        16,
        res=Some(1.0),
        unit=Some("d"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "Time",
        16,
        32,
        res=Some(0.0001),
        unit=Some("s"),
        unknown=Some(4294967295UL),
        out_of_range=Some(4294967294UL),
        reserved=Some(4294967293UL),
      ),
      sf(
        "Local Offset",
        48,
        16,
        res=Some(60.0),
        unit=Some("s"),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
    ],
  }
}

///|
/// PGN 129283 Cross Track Error (canboat Length 8).
pub fn pgn_meta_cross_track_error() -> @registry.PgnMetadata {
  {
    pgn: PGN_CROSS_TRACK_ERROR,
    name: "Cross Track Error",
    transport: SingleFrame,
    default_priority: 3,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf(
        "XTE mode",
        8,
        4,
        lookup_residual_mode(),
        unknown=Some(15UL),
        out_of_range=Some(14UL),
      ),
      bf("Reserved (bits 12..14)", 12, 2),
      lf("Navigation Terminated", 14, 2, lookup_yes_no(), unknown=Some(3UL)),
      sf(
        "XTE",
        16,
        32,
        res=Some(0.01),
        unit=Some("m"),
        unknown=Some(2147483647UL),
        out_of_range=Some(2147483646UL),
        reserved=Some(2147483645UL),
      ),
      bf("Reserved (bits 48..64)", 48, 16),
    ],
  }
}

///|
/// PGN 129539 GNSS DOPs (canboat Length 8). HDOP/VDOP/TDOP are signed
/// 16-bit fields per the pinned canboat layout.
pub fn pgn_meta_gnss_dops() -> @registry.PgnMetadata {
  {
    pgn: PGN_GNSS_DOPS,
    name: "GNSS DOPs",
    transport: SingleFrame,
    default_priority: 6,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      lf("Desired Mode", 8, 3, lookup_gnss_mode(), unknown=Some(7UL)),
      lf("Actual Mode", 11, 3, lookup_gnss_mode(), unknown=Some(7UL)),
      bf("Reserved (bits 14..16)", 14, 2),
      sf(
        "HDOP",
        16,
        16,
        res=Some(0.01),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      sf(
        "VDOP",
        32,
        16,
        res=Some(0.01),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
      sf(
        "TDOP",
        48,
        16,
        res=Some(0.01),
        unknown=Some(32767UL),
        out_of_range=Some(32766UL),
        reserved=Some(32765UL),
      ),
    ],
  }
}

///|
/// PGN 130306 Wind Data (canboat Length 8).
pub fn pgn_meta_wind_data() -> @registry.PgnMetadata {
  {
    pgn: PGN_WIND_DATA,
    name: "Wind Data",
    transport: SingleFrame,
    default_priority: 2,
    length: 8,
    fields: [
      uf(
        "SID",
        0,
        8,
        unknown=Some(255UL),
        out_of_range=Some(254UL),
        reserved=Some(253UL),
      ),
      uf(
        "Wind Speed",
        8,
        16,
        res=Some(0.01),
        unit=Some("m/s"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      uf(
        "Wind Angle",
        24,
        16,
        res=Some(0.0001),
        unit=Some("rad"),
        unknown=Some(65535UL),
        out_of_range=Some(65534UL),
        reserved=Some(65533UL),
      ),
      lf("Reference", 40, 3, lookup_wind_reference(), unknown=Some(7UL)),
      bf("Reserved (bits 43..64)", 43, 21),
    ],
  }
}

///|
/// Build a registry pre-loaded with the whole 20-PGN support set, ordered
/// and documented in docs/pgn-support.md.
pub fn default_registry() -> @registry.Registry {
  let r = @registry.Registry::new()
  r.register(pgn_meta_iso_ack())
  r.register(pgn_meta_iso_request())
  r.register(pgn_meta_iso_address_claim())
  r.register(pgn_meta_pgn_list())
  r.register(pgn_meta_system_time())
  r.register(pgn_meta_heartbeat())
  r.register(pgn_meta_product_info())
  r.register(pgn_meta_rudder())
  r.register(pgn_meta_vessel_heading())
  r.register(pgn_meta_rate_of_turn())
  r.register(pgn_meta_attitude())
  r.register(pgn_meta_magnetic_variation())
  r.register(pgn_meta_speed())
  r.register(pgn_meta_water_depth())
  r.register(pgn_meta_position_rapid())
  r.register(pgn_meta_cog_sog_rapid())
  r.register(pgn_meta_time_date())
  r.register(pgn_meta_cross_track_error())
  r.register(pgn_meta_gnss_dops())
  r.register(pgn_meta_wind_data())
  r
}
