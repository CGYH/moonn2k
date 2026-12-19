// PGN router: known PGNs decode through metadata; unknown PGNs pass
// through untouched.

///|
/// Result of routing one message through the registry.
#derive(@debug.Debug)
pub enum DecodedMessage {
  /// Known PGN decoded field-by-field via metadata.
  Known(
    pgn~ : Int32,
    name~ : String,
    fields~ : Array[(String, @codec.FieldValue)],
  )
  /// Unknown PGN: the original message, untouched. Never an error.
  Unknown(@message.Message)
}

///|
pub extend DecodedMessage with @debug.Debug::{to_repr}

///|
/// Does this layout contain a variable repeating PGN list (PGN 126464)?
fn has_pgn_list(meta : PgnMetadata) -> Bool {
  for f in meta.fields {
    if f.field_type is PgnList {
      return true
    }
  }
  false
}

///|
/// Decode a message. Known PGNs validate the exact payload length first;
/// errors for known PGNs always carry PGN and field context.
pub fn Registry::decode(
  self : Registry,
  msg : @message.Message,
) -> DecodedMessage raise @protocol.ProtocolError {
  let pgn = msg.pgn.value
  match self.lookup(pgn) {
    None => Unknown(msg)
    Some(meta) => {
      if has_pgn_list(meta) {
        return decode_pgn_list(meta, msg)
      }
      if meta.length > 0 && msg.payload.length() != meta.length {
        raise @protocol.InvalidPayloadLength(
          pgn~,
          expected=meta.length,
          actual=msg.payload.length(),
        )
      }
      let reader = @bits.BitReader::new(msg.payload)
      let available_bits = msg.payload.length() * 8
      let out : Array[(String, @codec.FieldValue)] = []
      for field in meta.fields {
        match field.field_type {
          Text | Opaque => {
            // Byte-oriented fields: bit_offset must be byte aligned.
            let start = field.bit_offset / 8
            let len = if field.bit_length < 0 {
              // -1: consume the remaining payload bytes.
              msg.payload.length() - start
            } else {
              field.bit_length / 8
            }
            if len < 0 || start + len > msg.payload.length() {
              raise @protocol.TruncatedField(
                pgn~,
                field=field.name,
                offset=field.bit_offset,
                needed=len * 8,
                available=available_bits,
              )
            }
            if field.field_type is Opaque {
              out.push(
                (
                  field.name,
                  @codec.Bytes(
                    Bytes::makei(len, fn(i) { msg.payload.at(start + i) }),
                  ),
                ),
              )
            } else {
              out.push((field.name, decode_text(msg.payload, start, len)))
            }
          }
          PgnList =>
            // Handled by decode_pgn_list above.
            raise @protocol.InvalidFieldValue(
              pgn~,
              field=field.name,
              reason="PGN list field is only valid inside the dedicated list layout",
            )
          other => {
            let raw = reader.read_uint(
              offset=field.bit_offset,
              bits=field.bit_length,
            ) catch {
              @protocol.BitsOutOfBounds(offset~, bits~, available~) =>
                raise @protocol.TruncatedField(
                  pgn~,
                  field=field.name,
                  offset~,
                  needed=bits,
                  available~,
                )
              e => raise e
            }
            let _ = other
            out.push((field.name, interpret(field, raw)))
          }
        }
      }
      Known(pgn~, name=meta.name, fields=out)
    }
  }
}

///|
/// Decode the variable-length PGN 126464 list layout: one function code byte
/// followed by n little-endian 24-bit PGN entries (1 + 3n bytes,
/// 0 <= n <= 74, payload <= 223 bytes). Length errors are structural: a
/// missing function code, a 1- or 2-byte residual tail, or an oversized
/// payload all fail before any entry is exposed.
fn decode_pgn_list(
  meta : PgnMetadata,
  msg : @message.Message,
) -> DecodedMessage raise @protocol.ProtocolError {
  let pgn = meta.pgn
  let payload = msg.payload
  let len = payload.length()
  if len < 1 {
    raise @protocol.InvalidPgnList(
      reason="missing function code byte",
      length=len,
    )
  }
  if len > @message.FAST_PACKET_MAX {
    raise @protocol.InvalidPgnList(
      reason="PGN list payload exceeds the 223-byte limit",
      length=len,
    )
  }
  if (len - 1) % 3 != 0 {
    raise @protocol.InvalidPgnList(
      reason="residual trailing bytes: payload must be 1 + 3n bytes",
      length=len,
    )
  }
  let reader = @bits.BitReader::new(payload)
  let out : Array[(String, @codec.FieldValue)] = []
  let fc_field = meta.fields[0]
  let fc_raw = reader.read_uint(offset=0, bits=8)
  out.push((fc_field.name, interpret(fc_field, fc_raw)))
  let entries : Array[UInt64] = []
  let n = (len - 1) / 3
  for i in 0..<n {
    let raw = reader.read_uint(offset=8 + i * 24, bits=24)
    entries.push(raw)
  }
  out.push((meta.fields[1].name, @codec.PgnList(entries)))
  Known(pgn~, name=meta.name, fields=out)
}

///|
/// Sign-extend a raw two's-complement bit pattern of `bits` bits.
fn sign_extend_bits(raw : UInt64, bits : Int32) -> Int64 {
  if bits >= 64 {
    return raw.reinterpret_as_int64()
  }
  let sign_bit = 1UL << (bits - 1)
  if raw.land(sign_bit) != 0UL {
    let ext_mask = ((1UL << bits) - 1UL).lnot()
    raw.lor(ext_mask).reinterpret_as_int64()
  } else {
    raw.reinterpret_as_int64()
  }
}

///|
/// Interpret a raw bit pattern per the field definition: exact
/// UnknownValue / OutOfRangeValue / ReservedValue sentinels first, then
/// lookup name, signedness and physical scaling. Valid zero is distinct
/// from every sentinel.
fn interpret(f : PgnField, raw : UInt64) -> @codec.FieldValue {
  match f.unknown_raw {
    Some(u) => if raw == u { return @codec.NotAvailable }
    None => ()
  }
  match f.out_of_range_raw {
    Some(u) => if raw == u { return @codec.OutOfRangeValue(raw) }
    None => ()
  }
  match f.reserved_raw {
    Some(u) => if raw == u { return @codec.ReservedValue(raw) }
    None => ()
  }
  match f.field_type {
    Lookup => {
      let mut name : String? = None
      for pair in f.lookup {
        if pair.0 == raw {
          name = Some(pair.1)
          break
        }
      }
      @codec.Lookup(raw, name)
    }
    Signed => {
      let v = sign_extend_bits(raw, f.bit_length)
      match f.resolution {
        Some(res) => @codec.SignedPhysical(v, res, offset_value(f.offset))
        None => @codec.Signed(v)
      }
    }
    Unsigned =>
      match f.resolution {
        Some(res) => @codec.Physical(raw, res, offset_value(f.offset))
        None => @codec.Unsigned(raw)
      }
    BitField => @codec.Bits(raw)
    // Text/Opaque/PgnList are handled in their dedicated branches above.
    Text | Opaque | PgnList => @codec.Unsigned(raw)
  }
}

///|
fn offset_value(o : Double?) -> Double {
  match o {
    Some(v) => v
    None => 0.0
  }
}

///|
/// Decode a fixed-length text field, stopping at NUL/0xFF padding and
/// dropping trailing whitespace-free bytes.
fn decode_text(
  payload : Bytes,
  start : Int32,
  len : Int32,
) -> @codec.FieldValue {
  let chars : Array[Char] = []
  for i in 0..<len {
    let b = payload.at(start + i).to_int()
    if b == 0 || b == 0xFF {
      break
    }
    // Printable ASCII only in the declared text fields; other bytes become '?'.
    if b >= 0x20 && b <= 0x7E {
      chars.push(b.unsafe_to_char())
    } else {
      chars.push('?')
    }
  }
  let out = StringBuilder()
  for c in chars {
    out.write_char(c)
  }
  @codec.Text(out.to_string())
}
