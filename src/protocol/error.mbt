// Structured protocol errors for the moonn2k core.
//
// Every variant carries typed context (raw values, PGN, field name, offsets,
// limits) instead of pre-formatted strings, so callers can classify failures
// without parsing messages. Normal unknown PGNs are NOT errors: UnknownPgn is
// only raised when a caller explicitly opts into strict-known mode.

///|
/// Structured protocol error covering every failure mode in the core.
#derive(@debug.Debug)
pub(all) suberror ProtocolError {
  /// Raw value outside the 29-bit extended identifier range, or a field
  /// rejected while constructing an identifier.
  InvalidCanId(raw~ : UInt32, reason~ : String)
  /// CAN frame payload outside the 0..8 byte range.
  InvalidFrameLength(length~ : Int32, reason~ : String)
  /// Hexadecimal text could not be parsed (odd length, invalid characters).
  InvalidHex(reason~ : String, input~ : String)
  /// A typed PGN field needs more bits/bytes than the payload provides.
  TruncatedField(
    pgn~ : Int32,
    field~ : String,
    offset~ : Int32,
    needed~ : Int32,
    available~ : Int32,
  )
  /// A known PGN payload has the wrong length for its registered layout.
  /// `expected` is the exact length, or -1 when the layout is variable
  /// (PGN 126464); `actual` is the received payload length in bytes.
  InvalidPayloadLength(pgn~ : Int32, expected~ : Int32, actual~ : Int32)
  /// PGN 126464 list structure violation: missing function code, residual
  /// trailing bytes (1 or 2), or a payload longer than 223 bytes.
  InvalidPgnList(reason~ : String, length~ : Int32)
  /// A field value violates its PGN definition (range, enum, encoding).
  InvalidFieldValue(pgn~ : Int32, field~ : String, reason~ : String)
  /// A field uses a type this build does not support.
  UnsupportedFieldType(pgn~ : Int32, field~ : String, type_name~ : String)
  /// Fast Packet declared length outside 9..223.
  InvalidFastPacketLength(declared~ : Int32, reason~ : String)
  /// A Fast Packet frame does not fit the current session state.
  UnexpectedFastFrame(
    reason~ : String,
    pgn~ : Int32,
    source~ : Int32,
    sequence_id~ : Int32,
    frame_index~ : Int32,
  )
  /// Same session and frame index but different payload bytes.
  ConflictingDuplicateFrame(
    pgn~ : Int32,
    source~ : Int32,
    sequence_id~ : Int32,
    frame_index~ : Int32,
  )
  /// More concurrent reassembly sessions than the configured limit.
  SessionLimitExceeded(limit~ : Int32)
  /// Payload larger than the Fast Packet maximum (223 bytes).
  PayloadTooLarge(length~ : Int32, limit~ : Int32)
  /// Only raised in explicit strict-known mode; never by the default router.
  UnknownPgn(pgn~ : Int32)
  /// A bit-level read/write runs past the end of the buffer.
  BitsOutOfBounds(offset~ : Int32, bits~ : Int32, available~ : Int32)
}

///|
/// Promote the derived debug rendering to a regular method (toolchain
/// deprecates implicit promotion).
pub extend ProtocolError with @debug.Debug::{to_repr}

///|
/// Stable machine-readable variant name, used in CLI errors and replay
/// diagnostics.
pub fn ProtocolError::code(self : ProtocolError) -> String {
  match self {
    InvalidCanId(..) => "InvalidCanId"
    InvalidFrameLength(..) => "InvalidFrameLength"
    InvalidHex(..) => "InvalidHex"
    TruncatedField(..) => "TruncatedField"
    InvalidPayloadLength(..) => "InvalidPayloadLength"
    InvalidPgnList(..) => "InvalidPgnList"
    InvalidFieldValue(..) => "InvalidFieldValue"
    UnsupportedFieldType(..) => "UnsupportedFieldType"
    InvalidFastPacketLength(..) => "InvalidFastPacketLength"
    UnexpectedFastFrame(..) => "UnexpectedFastFrame"
    ConflictingDuplicateFrame(..) => "ConflictingDuplicateFrame"
    SessionLimitExceeded(..) => "SessionLimitExceeded"
    PayloadTooLarge(..) => "PayloadTooLarge"
    UnknownPgn(..) => "UnknownPgn"
    BitsOutOfBounds(..) => "BitsOutOfBounds"
  }
}

///|
/// Human-readable message (without a line number; replay adds those).
pub fn ProtocolError::message(self : ProtocolError) -> String {
  match self {
    InvalidCanId(raw~, reason~) =>
      "invalid CAN identifier " + raw.to_string() + ": " + reason
    InvalidFrameLength(length~, reason~) =>
      "invalid frame length " + length.to_string() + ": " + reason
    InvalidHex(reason~, ..) => "invalid hex: " + reason
    TruncatedField(field~, needed~, available~, ..) =>
      "field '" +
      field +
      "' needs " +
      needed.to_string() +
      " bits, only " +
      available.to_string() +
      " available"
    InvalidPayloadLength(pgn~, expected~, actual~) =>
      "PGN " +
      pgn.to_string() +
      " expects payload length " +
      expected.to_string() +
      " bytes, got " +
      actual.to_string()
    InvalidPgnList(reason~, length~) =>
      "PGN 126464 list length " + length.to_string() + " invalid: " + reason
    InvalidFieldValue(field~, reason~, ..) => "field '" + field + "': " + reason
    UnsupportedFieldType(field~, type_name~, ..) =>
      "field '" + field + "' uses unsupported type " + type_name
    InvalidFastPacketLength(declared~, reason~) =>
      "invalid Fast Packet declared length " +
      declared.to_string() +
      ": " +
      reason
    UnexpectedFastFrame(reason~, frame_index~, ..) =>
      "unexpected Fast Packet frame " + frame_index.to_string() + ": " + reason
    ConflictingDuplicateFrame(frame_index~, ..) =>
      "conflicting duplicate frame at counter " + frame_index.to_string()
    SessionLimitExceeded(limit~) =>
      "concurrent reassembly session limit reached: " + limit.to_string()
    PayloadTooLarge(length~, limit~) =>
      "payload length " +
      length.to_string() +
      " exceeds limit " +
      limit.to_string()
    UnknownPgn(pgn~) => "unknown PGN " + pgn.to_string()
    BitsOutOfBounds(offset~, bits~, available~) =>
      "bits " +
      offset.to_string() +
      "+" +
      bits.to_string() +
      " exceed available " +
      available.to_string()
  }
}

///|
/// Structured context entries (stable order) for JSON error envelopes.
pub fn ProtocolError::context(self : ProtocolError) -> Array[(String, String)] {
  match self {
    InvalidCanId(raw~, ..) => [("raw", raw.to_string())]
    InvalidFrameLength(length~, ..) => [("length", length.to_string())]
    InvalidHex(input~, ..) => [("input", input)]
    TruncatedField(pgn~, field~, offset~, needed~, available~) =>
      [
        ("pgn", pgn.to_string()),
        ("field", field),
        ("offset", offset.to_string()),
        ("needed", needed.to_string()),
        ("available", available.to_string()),
      ]
    InvalidPayloadLength(pgn~, expected~, actual~) =>
      [
        ("pgn", pgn.to_string()),
        ("expected", expected.to_string()),
        ("actual", actual.to_string()),
      ]
    InvalidPgnList(length~, ..) =>
      [("pgn", "126464"), ("length", length.to_string())]
    InvalidFieldValue(pgn~, field~, ..) =>
      [("pgn", pgn.to_string()), ("field", field)]
    UnsupportedFieldType(pgn~, field~, type_name~) =>
      [("pgn", pgn.to_string()), ("field", field), ("type", type_name)]
    InvalidFastPacketLength(declared~, ..) =>
      [("declared", declared.to_string())]
    UnexpectedFastFrame(pgn~, source~, sequence_id~, frame_index~, ..) =>
      [
        ("pgn", pgn.to_string()),
        ("source", source.to_string()),
        ("sequence_id", sequence_id.to_string()),
        ("frame_index", frame_index.to_string()),
      ]
    ConflictingDuplicateFrame(pgn~, source~, sequence_id~, frame_index~) =>
      [
        ("pgn", pgn.to_string()),
        ("source", source.to_string()),
        ("sequence_id", sequence_id.to_string()),
        ("frame_index", frame_index.to_string()),
      ]
    SessionLimitExceeded(limit~) => [("limit", limit.to_string())]
    PayloadTooLarge(length~, limit~) =>
      [("length", length.to_string()), ("limit", limit.to_string())]
    UnknownPgn(pgn~) => [("pgn", pgn.to_string())]
    BitsOutOfBounds(offset~, bits~, available~) =>
      [
        ("offset", offset.to_string()),
        ("bits", bits.to_string()),
        ("available", available.to_string()),
      ]
  }
}
