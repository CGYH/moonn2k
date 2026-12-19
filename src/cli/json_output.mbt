// Stable JSON rendering helpers.
//
// Key order is fixed at the call sites, numbers are rendered without
// locale influence, and no machine-specific data ever enters the output.

///|
/// CLI/tool version reported in every JSON envelope.
/// Must be bumped together with `version` in `moon.mod`: the two are separate
/// literals and nothing cross-checks them, so a release that forgets this line
/// leaves the CLI reporting the previous version while the published package
/// claims the new one.
pub const VERSION : String = "0.2.0"

///|
/// Format a double with fixed 11-decimal precision (trailing zeros trimmed,
/// at least one fractional digit), with no exponent notation, so output is
/// identical across targets. 11 decimals keep 1e-7 degree positions and
/// the 3.125e-8 rad/s rate unit (raw 1 = 0.00000003125) exact while staying
/// within Int64 range for the value ranges declared by the supported PGNs.
pub fn format_double(v : Double) -> String {
  let neg = v < 0.0
  let a = if neg { -v } else { v }
  let scale = 100000000000.0
  let scaled = (a * scale + 0.5).to_int64()
  render_fixed(scaled, neg)
}

///|
/// All supported field resolutions are integer multiples of 1e-11.
/// Scale the unit first so a large raw count cannot amplify rounding noise.
fn format_count(raw : Int64, resolution : Double, offset : Double) -> String {
  let unit = (resolution * 100000000000.0 + 0.5).to_int64()
  let scaled = raw * unit + (offset * 100000000000.0).to_int64()
  render_fixed(if scaled < 0L { -scaled } else { scaled }, scaled < 0L)
}

///|
fn render_fixed(scaled : Int64, neg : Bool) -> String {
  let whole = scaled / 100000000000L
  let frac = scaled % 100000000000L
  let sign = if neg && scaled != 0L { "-" } else { "" }
  if frac == 0L {
    return sign + whole.to_string() + ".0"
  }
  let digits = frac.to_string()
  let padded = StringBuilder()
  for _ in 0..<(11 - digits.length()) {
    padded.write_char('0')
  }
  padded.write_string(digits)
  let frac_str = padded.to_string()
  // Trim trailing zeros, keeping at least one fractional digit.
  let mut end = frac_str.length()
  while end > 1 && frac_str.at(end - 1).to_int() == 48 {
    end = end - 1
  }
  let kept = StringBuilder()
  for i in 0..<end {
    kept.write_char(frac_str.at(i).to_int().unsafe_to_char())
  }
  sign + whole.to_string() + "." + kept.to_string()
}

///|
/// Render an unsigned 64-bit value as a decimal string. Values that may
/// exceed JSON safe integers are rendered by the caller as strings
pub fn u64_to_string(v : UInt64) -> String {
  v.to_string()
}

///|
/// JSON string escape for a String value (quotes included).
pub fn json_string(s : String) -> String {
  @json.Json::string(s).stringify(escape_slash=false)
}

///|
/// Success envelope.
pub fn envelope_ok(command : String, data_json : String) -> String {
  "{\"tool\":\"moonn2k\",\"version\":\"" +
  VERSION +
  "\",\"command\":" +
  json_string(command) +
  ",\"ok\":true,\"data\":" +
  data_json +
  ",\"diagnostics\":[]}"
}

///|
/// Error envelope. Context entries keep insertion order.
pub fn envelope_err(
  command : String,
  code : String,
  message : String,
  context~ : Array[(String, String)] = [],
) -> String {
  let out = StringBuilder()
  out.write_string(
    "{\"tool\":\"moonn2k\",\"version\":\"" +
    VERSION +
    "\",\"command\":" +
    json_string(command) +
    ",\"ok\":false,\"error\":{\"code\":" +
    json_string(code) +
    ",\"message\":" +
    json_string(message),
  )
  if context.length() > 0 {
    out.write_string(",\"context\":{")
    for i, pair in context {
      if i > 0 {
        out.write_string(",")
      }
      out.write_string(json_string(pair.0) + ":" + json_string(pair.1))
    }
    out.write_string("}")
  }
  out.write_string("},\"diagnostics\":[]}")
  out.to_string()
}
