// Field value model.
//
// The raw value and the physical value are both preserved: Physical keeps
// raw + resolution + offset so the physical quantity is derived on demand
// without ever collapsing everything into a single Double. Illegal enum
// values surface as Lookup(raw, None) instead of pretending a name.
//
// Sentinel states come from the pinned canboat field definitions:
//   UnknownValue      -> NotAvailable       (not provided / unknown)
//   OutOfRangeValue   -> OutOfRangeValue    (invalid / out of range)
//   ReservedValue     -> ReservedValue      (reserved by the definition)
// A lookup raw value that has no name and is not one of the sentinels
// stays Lookup(raw, None). Valid zero is always distinct from all three.

///|
/// Decoded value of one PGN field.
#derive(@debug.Debug, Eq)
pub(all) enum FieldValue {
  /// Raw unsigned integer as stored on the wire.
  Unsigned(UInt64)
  /// Raw two's-complement signed integer.
  Signed(Int64)
  /// Physical quantity: `value = raw * resolution + offset`, with the raw
  /// bits kept alongside.
  Physical(UInt64, Double, Double)
  /// Physical quantity for two's-complement signed fields:
  /// `value = v * resolution + offset` with the sign-extended value kept.
  SignedPhysical(Int64, Double, Double)
  /// Enum/lookup entry; None when the raw value has no known name.
  Lookup(UInt64, String?)
  /// Bit field (flags), raw only.
  Bits(UInt64)
  /// Text payload (e.g. Product Information strings).
  Text(String)
  /// Opaque byte payload.
  Bytes(Bytes)
  /// Variable-length PGN list (PGN 126464): the 24-bit entries in order.
  PgnList(Array[UInt64])
  /// Field raw value equals the field's declared UnknownValue sentinel.
  NotAvailable
  /// Field raw value equals the field's declared OutOfRangeValue sentinel.
  OutOfRangeValue(UInt64)
  /// Field raw value equals the field's declared ReservedValue sentinel.
  ReservedValue(UInt64)
}

///|
/// Promote derived trait methods to regular methods.
pub extend FieldValue with @debug.Debug::{to_repr}

///|
pub extend FieldValue with Eq::{not_equal, equal}

///|
/// The raw bit pattern behind a value, when one exists.
pub fn FieldValue::raw(self : FieldValue) -> UInt64? {
  match self {
    Unsigned(raw) => Some(raw)
    Signed(raw) => Some(raw.reinterpret_as_uint64())
    Physical(raw, _, _) => Some(raw)
    SignedPhysical(v, _, _) => Some(v.reinterpret_as_uint64())
    Lookup(raw, _) => Some(raw)
    Bits(raw) => Some(raw)
    Text(_) => None
    Bytes(_) => None
    PgnList(_) => None
    NotAvailable => None
    OutOfRangeValue(raw) => Some(raw)
    ReservedValue(raw) => Some(raw)
  }
}

///|
/// Physical value: `raw * resolution + offset` for unsigned fields and
/// `v * resolution + offset` for signed fields. Sentinel states and
/// non-numeric values carry no physical quantity.
pub fn FieldValue::physical(self : FieldValue) -> Double? {
  match self {
    Physical(raw, resolution, offset) =>
      Some(raw.to_double() * resolution + offset)
    SignedPhysical(v, resolution, offset) =>
      Some(v.to_double() * resolution + offset)
    _ => None
  }
}
