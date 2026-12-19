// Generic field encoder: the inverse of Registry::decode, driven by the
// same metadata.

///|
/// Encode typed field values into a payload using the metadata layout.
/// Field names must match the metadata exactly. UnknownValue sentinels come
/// from the field definition (no implicit all-ones guess); OutOfRangeValue
/// and ReservedValue write the raw bit pattern they carry. Text fields are
/// NUL padded. PGN 126464 uses the dedicated list path automatically.
pub fn Registry::encode_fields(
  _self : Registry,
  meta : PgnMetadata,
  fields : Array[(String, @codec.FieldValue)],
) -> Bytes raise @protocol.ProtocolError {
  let by_name : Map[String, @codec.FieldValue] = Map([])
  for pair in fields {
    let _ = by_name.set(pair.0, pair.1)
  }
  if has_pgn_list(meta) {
    return encode_pgn_list(meta, by_name)
  }
  if meta.length <= 0 {
    raise @protocol.InvalidFieldValue(
      pgn=meta.pgn,
      field="<payload>",
      reason="encode requires a fixed payload length",
    )
  }
  let writer = @bits.BitWriter::new(meta.length)
  for f in meta.fields {
    let value = match by_name.get(f.name) {
      Some(v) => v
      None =>
        raise @protocol.InvalidFieldValue(
          pgn=meta.pgn,
          field=f.name,
          reason="missing value for declared field",
        )
    }
    write_field(writer, meta.pgn, f, value)
  }
  writer.to_bytes()
}

///|
/// Encode the variable PGN list layout (PGN 126464): function code byte plus
/// n little-endian 24-bit entries, 0 <= n <= 74, total 1..223 bytes.
fn encode_pgn_list(
  meta : PgnMetadata,
  by_name : Map[String, @codec.FieldValue],
) -> Bytes raise @protocol.ProtocolError {
  let fc_field = meta.fields[0]
  let list_field = meta.fields[1]
  let fc_value = match by_name.get(fc_field.name) {
    Some(v) => v
    None =>
      raise @protocol.InvalidFieldValue(
        pgn=meta.pgn,
        field=fc_field.name,
        reason="missing function code",
      )
  }
  let fc_raw = raw_for_write(meta.pgn, fc_field, fc_value)
  if fc_raw > 255UL {
    raise @protocol.InvalidFieldValue(
      pgn=meta.pgn,
      field=fc_field.name,
      reason="function code must fit in 8 bits",
    )
  }
  let entries : Array[UInt64] = match by_name.get(list_field.name) {
    Some(@codec.PgnList(entries)) => entries
    Some(_) =>
      raise @protocol.InvalidFieldValue(
        pgn=meta.pgn,
        field=list_field.name,
        reason="expected a PGN list value",
      )
    None =>
      raise @protocol.InvalidFieldValue(
        pgn=meta.pgn,
        field=list_field.name,
        reason="missing PGN list",
      )
  }
  if entries.length() > 74 {
    raise @protocol.InvalidPgnList(
      reason="PGN list has more than 74 entries",
      length=1 + entries.length() * 3,
    )
  }
  let len = 1 + entries.length() * 3
  let writer = @bits.BitWriter::new(len)
  writer.write_uint(offset=0, bits=8, fc_raw)
  for i, entry in entries {
    if entry > 0xFFFFFFUL {
      raise @protocol.InvalidFieldValue(
        pgn=meta.pgn,
        field=list_field.name,
        reason="PGN entry does not fit in 24 bits",
      )
    }
    writer.write_uint(offset=8 + i * 24, bits=24, entry)
  }
  writer.to_bytes()
}

///|
/// Extract the unsigned raw bit pattern to write for one field value.
fn raw_for_write(
  pgn : Int32,
  f : PgnField,
  value : @codec.FieldValue,
) -> UInt64 raise @protocol.ProtocolError {
  match value {
    @codec.NotAvailable =>
      match f.unknown_raw {
        Some(na) => na
        None =>
          raise @protocol.InvalidFieldValue(
            pgn~,
            field=f.name,
            reason="field definition has no UnknownValue sentinel",
          )
      }
    @codec.Unsigned(raw) => check_unsigned_fits(pgn, f, raw)
    @codec.Physical(raw, _, _) => check_unsigned_fits(pgn, f, raw)
    @codec.Lookup(raw, _) => check_unsigned_fits(pgn, f, raw)
    @codec.Bits(raw) => check_unsigned_fits(pgn, f, raw)
    @codec.OutOfRangeValue(raw) if f.out_of_range_raw == Some(raw) =>
      check_unsigned_fits(pgn, f, raw)
    @codec.ReservedValue(raw) if f.reserved_raw == Some(raw) =>
      check_unsigned_fits(pgn, f, raw)
    @codec.OutOfRangeValue(_) | @codec.ReservedValue(_) =>
      raise @protocol.InvalidFieldValue(
        pgn~,
        field=f.name,
        reason="sentinel does not match this field's declaration",
      )
    @codec.Signed(v) => {
      check_signed_fits(pgn, f, v)
      v.reinterpret_as_uint64()
    }
    @codec.SignedPhysical(v, _, _) => {
      check_signed_fits(pgn, f, v)
      v.reinterpret_as_uint64()
    }
    _ =>
      raise @protocol.InvalidFieldValue(
        pgn~,
        field=f.name,
        reason="value kind cannot be encoded as an integer field",
      )
  }
}

///|
/// Reject raw values that would be silently truncated by the writer.
fn check_unsigned_fits(
  pgn : Int32,
  f : PgnField,
  raw : UInt64,
) -> UInt64 raise @protocol.ProtocolError {
  if f.bit_length < 64 && raw >= 1UL << f.bit_length {
    raise @protocol.InvalidFieldValue(
      pgn~,
      field=f.name,
      reason="raw value does not fit the declared field width",
    )
  }
  raw
}

///|
/// Reject signed values outside the declared two's-complement width.
fn check_signed_fits(
  pgn : Int32,
  f : PgnField,
  v : Int64,
) -> Unit raise @protocol.ProtocolError {
  if f.field_type != Signed {
    if v < 0L {
      raise @protocol.InvalidFieldValue(
        pgn~,
        field=f.name,
        reason="negative value for an unsigned field",
      )
    }
    let _ = check_unsigned_fits(pgn, f, v.reinterpret_as_uint64())
    return
  }
  if f.bit_length < 64 {
    let limit = 1L << (f.bit_length - 1)
    if v < -limit || v > limit - 1L {
      raise @protocol.InvalidFieldValue(
        pgn~,
        field=f.name,
        reason="signed value does not fit the declared field width",
      )
    }
  }
}

///|
/// Write one field value into the fixed-length writer.
fn write_field(
  writer : @bits.BitWriter,
  pgn : Int32,
  f : PgnField,
  value : @codec.FieldValue,
) -> Unit raise @protocol.ProtocolError {
  if (f.field_type == Text) != (value is @codec.Text(_)) ||
    (f.field_type == Opaque) != (value is @codec.Bytes(_)) {
    raise @protocol.InvalidFieldValue(
      pgn~,
      field=f.name,
      reason="text or byte value does not match field type",
    )
  }
  match value {
    @codec.Text(s) => encode_text(writer, pgn, f, s)
    @codec.Bytes(b) => {
      let len = if f.bit_length < 0 { 0 } else { f.bit_length / 8 }
      if b.length() > len {
        raise @protocol.InvalidFieldValue(
          pgn~,
          field=f.name,
          reason="byte payload longer than declared field",
        )
      }
      for i in 0..<b.length() {
        writer.write_uint(
          offset=f.bit_offset + i * 8,
          bits=8,
          b.at(i).to_int().to_uint64(),
        )
      }
    }
    _ => {
      let raw = raw_for_write(pgn, f, value)
      if f.field_type is Signed {
        // Signed fields write the two's-complement low bits; raw already
        // carries the sign-extended pattern for Signed/SignedPhysical.
        match value {
          @codec.Signed(v) =>
            writer.write_int(offset=f.bit_offset, bits=f.bit_length, v)
          @codec.SignedPhysical(v, _, _) =>
            writer.write_int(offset=f.bit_offset, bits=f.bit_length, v)
          _ => writer.write_uint(offset=f.bit_offset, bits=f.bit_length, raw)
        }
      } else {
        writer.write_uint(offset=f.bit_offset, bits=f.bit_length, raw)
      }
    }
  }
}

///|
/// Write a text field: printable ASCII bytes, then NUL padding.
fn encode_text(
  writer : @bits.BitWriter,
  pgn : Int32,
  f : PgnField,
  text : String,
) -> Unit raise @protocol.ProtocolError {
  let capacity = f.bit_length / 8
  let chars : Array[Int32] = []
  for ch in text {
    let code = ch.to_int()
    if code < 0x20 || code > 0x7E {
      raise @protocol.InvalidFieldValue(
        pgn~,
        field=f.name,
        reason="text fields accept printable ASCII only",
      )
    }
    chars.push(code)
  }
  if chars.length() > capacity {
    raise @protocol.InvalidFieldValue(
      pgn~,
      field=f.name,
      reason="text longer than declared field",
    )
  }
  for i in 0..<capacity {
    let byte = if i < chars.length() { chars[i] } else { 0 }
    writer.write_uint(offset=f.bit_offset + i * 8, bits=8, byte.to_uint64())
  }
}
