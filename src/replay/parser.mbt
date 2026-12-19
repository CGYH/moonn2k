// candump-style log line parser for replay (M3).
//
// Minimal supported format (one physical line):
//   (seconds.microseconds) interface 8-hex-digit-ID#data-hex
// Examples:
//   (0.000000) can0 18EA2496#14F001
//   (0.000000) can0 19F01424#8086340878036D6F
//
// - LF and CRLF line endings are accepted by the caller's line splitter;
//   a trailing CR is also tolerated here for direct API use.
// - Blank lines are skipped but keep their physical line number.
// - Hex digits may be upper or lower case; timestamps use exactly six
//   fractional digits (microseconds).
// - Malformed records never join the next valid message: each returns an
//   Error with a stable code and a human-readable message.

///|
/// One valid log record.
#derive(@debug.Debug)
pub(all) struct LogRecord {
  at_us : Int64
  interface : String
  id : @identifier.CanId
  frame : @frame.CanFrame
  line : Int32
  raw_id : UInt32
}

///|
/// Result of parsing one physical line.
#derive(@debug.Debug)
pub(all) enum ParsedLine {
  Empty
  Record(LogRecord)
  Error(code~ : String, message~ : String)
}

///|
/// Parse one physical line. `line` is 1-based and only carried by Record;
/// the caller attaches the line number to Error diagnostics.
pub fn parse_log_line(text : String, line : Int32) -> ParsedLine {
  let s = trim_text(text)
  let len = s.length()
  if len == 0 {
    return Empty
  }
  if s.at(0).to_int() != 40 {
    return Error(code="MalformedLine", message="line must start with '('")
  }
  let mut close = -1
  for i in 1..<len {
    if s.at(i).to_int() == 41 {
      close = i
      break
    }
  }
  if close < 0 {
    return Error(code="MalformedLine", message="missing ')' after timestamp")
  }
  let time_text = substr(s, 1, close)
  let at_us = match parse_timestamp(time_text) {
    Some(v) => v
    None =>
      return Error(
        code="InvalidTime",
        message="timestamp must be (seconds.microseconds) with 6 fractional digits",
      )
  }
  let tokens = split_tokens(s, close + 1)
  if tokens.length() != 2 {
    return Error(
      code="MalformedLine",
      message="expected: (seconds.microseconds) interface ID#DATA",
    )
  }
  let iface = tokens[0]
  let body = tokens[1]
  let mut hash = -1
  for i in 0..<body.length() {
    if body.at(i).to_int() == 35 {
      hash = i
      break
    }
  }
  if hash < 0 {
    return Error(
      code="MalformedLine",
      message="missing '#' between ID and data",
    )
  }
  let id_text = substr(body, 0, hash)
  let data_text = substr(body, hash + 1, body.length())
  // CAN FD marker uses '##' after the identifier.
  if data_text.length() > 0 && data_text.at(0).to_int() == 35 {
    return Error(code="CanFd", message="CAN FD frames are not supported")
  }
  // Remote frames: candump writes '#' followed by 'R' (optionally a length).
  if data_text.length() > 0 &&
    (data_text.at(0).to_int() == 82 || data_text.at(0).to_int() == 114) {
    return Error(code="RemoteFrame", message="remote frames are not supported")
  }
  // Standard 11-bit identifiers are printed with 3 hex digits by candump.
  if id_text.length() == 3 && all_hex(id_text) {
    return Error(
      code="StandardFrame",
      message="standard 11-bit frames are not supported; expected an 8-digit extended ID",
    )
  }
  if id_text.length() != 8 || !all_hex(id_text) {
    return Error(
      code="InvalidCanId",
      message="identifier must be exactly 8 hex digits (29-bit extended ID)",
    )
  }
  let raw = match parse_hex_u32(id_text) {
    Some(v) => v
    None =>
      return Error(
        code="InvalidCanId",
        message="identifier is not valid hexadecimal",
      )
  }
  if raw > 0x1FFFFFFFU {
    return Error(
      code="ErrorFrame",
      message="identifier exceeds the 29-bit extended range (error frame)",
    )
  }
  let id = @identifier.CanId::from_raw(raw) catch {
    _ => return Error(code="InvalidCanId", message="invalid CAN identifier")
  }
  if data_text.length() % 2 != 0 {
    return Error(
      code="OddNibbles",
      message="data hex has an odd number of nibbles",
    )
  }
  if data_text.length() > 16 {
    return Error(
      code="TooLongData",
      message="classic CAN data must be at most 8 bytes",
    )
  }
  let bytes = bytes_from_hex(data_text) catch {
    _ =>
      return Error(
        code="InvalidDataHex",
        message="data contains a non-hex character",
      )
  }
  let frame = @frame.CanFrame::make(id, bytes) catch {
    _ =>
      return Error(
        code="InvalidFrameLength",
        message="frame data violates the 8-byte limit",
      )
  }
  Record({ at_us, interface: iface, id, frame, line, raw_id: raw, })
}

///|
fn is_space_code(c : Int32) -> Bool {
  c == 32 || c == 9 || c == 13
}

///|
/// Trim ASCII whitespace (space, tab, CR) from both ends. LF is handled by
/// the caller's line splitter.
fn trim_text(s : String) -> String {
  let n = s.length()
  let mut start = 0
  while start < n && is_space_code(s.at(start).to_int()) {
    start = start + 1
  }
  let mut end = n
  while end > start && is_space_code(s.at(end - 1).to_int()) {
    end = end - 1
  }
  substr(s, start, end)
}

///|
fn substr(s : String, start : Int32, end : Int32) -> String {
  let out = StringBuilder()
  for i in start..<end {
    out.write_char(s.at(i).to_int().unsafe_to_char())
  }
  out.to_string()
}

///|
/// Split on ASCII whitespace (space/tab/CR), skipping consecutive runs.
fn split_tokens(s : String, start : Int32) -> Array[String] {
  let out : Array[String] = []
  let n = s.length()
  let mut i = start
  while i < n {
    while i < n && is_space_code(s.at(i).to_int()) {
      i = i + 1
    }
    if i >= n {
      break
    }
    let begin = i
    while i < n && !is_space_code(s.at(i).to_int()) {
      i = i + 1
    }
    out.push(substr(s, begin, i))
  }
  out
}

///|
fn is_digit(c : Int32) -> Bool {
  c >= 48 && c <= 57
}

///|
/// Parse "(seconds.microseconds)" content into integer microseconds.
fn parse_timestamp(inner : String) -> Int64? {
  let n = inner.length()
  if n < 8 {
    return None
  }
  let mut dot = -1
  for i in 0..<n {
    let c = inner.at(i).to_int()
    if c == 46 {
      if dot >= 0 {
        return None
      }
      dot = i
    } else if !is_digit(c) {
      return None
    }
  }
  if dot <= 0 {
    return None
  }
  // Exactly six fractional digits (microseconds).
  if n - dot - 1 != 6 {
    return None
  }
  let mut sec : Int64 = 0L
  for i in 0..<dot {
    let d = (inner.at(i).to_int() - 48).to_int64()
    if sec > (9223372036854775807L - d) / 10L {
      return None
    }
    sec = sec * 10L + d
  }
  let mut usec : Int64 = 0L
  for i in (dot + 1)..<n {
    usec = usec * 10L + (inner.at(i).to_int() - 48).to_int64()
  }
  if usec >= 1000000L {
    return None
  }
  if sec > (9223372036854775807L - usec) / 1000000L {
    return None
  }
  Some(sec * 1000000L + usec)
}

///|
fn all_hex(s : String) -> Bool {
  for ch in s {
    let c = ch.to_int()
    if !((c >= 48 && c <= 57) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102)) {
      return false
    }
  }
  true
}

///|
fn hex_val_code(c : Int32) -> Int32? {
  if c >= 48 && c <= 57 {
    Some(c - 48)
  } else if c >= 65 && c <= 70 {
    Some(c - 55)
  } else if c >= 97 && c <= 102 {
    Some(c - 87)
  } else {
    None
  }
}

///|
fn parse_hex_u32(s : String) -> UInt32? {
  let mut v : UInt32 = 0U
  for ch in s {
    match hex_val_code(ch.to_int()) {
      Some(d) => v = (v << 4).lor(d.reinterpret_as_uint())
      None => return None
    }
  }
  Some(v)
}

///|
fn bytes_from_hex(s : String) -> Bytes raise @protocol.ProtocolError {
  let n = s.length()
  if n % 2 != 0 {
    raise @protocol.InvalidHex(reason="odd nibble count", input=s)
  }
  let out = Bytes::makei(n / 2, fn(i) {
    let hi = match hex_val_code(s.at(i * 2).to_int()) {
      Some(v) => v
      None => -1
    }
    let lo = match hex_val_code(s.at(i * 2 + 1).to_int()) {
      Some(v) => v
      None => -1
    }
    if hi < 0 || lo < 0 {
      0
    } else {
      ((hi << 4) | lo).to_byte()
    }
  })
  // Validate every pair before returning: makei above cannot raise.
  for i in 0..<n {
    if hex_val_code(s.at(i).to_int()) is None {
      raise @protocol.InvalidHex(reason="non-hex character in data", input=s)
    }
  }
  out
}
