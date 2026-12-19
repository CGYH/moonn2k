// Replay command: argument handling, JSON/human rendering and exit codes.
//
// Exit code contract for `replay`:
//   0  analysis completed; missing fragments / no reply are findings, not errors
//   2  usage error (missing --file)
//   3  input error: file unreadable or malformed/backward-time log lines
//   4  protocol error: a frame/message violated a known PGN or Fast Packet rule
// On JSON mode the analysis envelope is always written to stdout, including
// already processed records; when errors occurred `ok` is false, an `error`
// object is present and the exit code is 3 or 4. Format errors take priority.

///|
pub fn replay_file_path(args : Array[String]) -> String? {
  let (flags, _) = parse_flags(args, 1)
  match flags.get("--file") {
    Some(p) => if p.length() == 0 { None } else { Some(p) }
    None => None
  }
}

///|
/// Dispatch target when no native file adapter is present (other targets) or
/// when `--file` was not given.
pub fn run_replay_unavailable(args : Array[String]) -> Output {
  match replay_file_path(args) {
    None => usage_error("replay", "missing --file <path>")
    Some(_) =>
      input_error(
        "replay", "FileUnavailable", "replay requires the native file reader; run moon run cmd/n2k --target native -- replay --file <path>",
      )
  }
}

///|
/// Native adapter could not read the file (e.g. missing file).
pub fn run_replay_missing_file(args : Array[String]) -> Output {
  match replay_file_path(args) {
    None => usage_error("replay", "missing --file <path>")
    Some(path) =>
      input_error("replay", "FileError", "cannot read log file: " + path)
  }
}

///|
/// Run replay over already-split physical lines (1-based numbering by
/// position). The native main obtains the lines from the file adapter; tests
/// call this directly.
pub fn run_replay_lines(args : Array[String], lines : Array[String]) -> Output {
  let (flags, _) = parse_flags(args, 1)
  if replay_file_path(args) is None {
    return usage_error("replay", "missing --file <path>")
  }
  let rp = @replay.Replay::new(@replay.ReplayConfig::default())
  for i, line in lines {
    rp.ingest_line(line, i + 1)
  }
  let result = rp.finish()
  let data_json = replay_data_json(result)
  let diags_json = replay_diags_json(result.diagnostics)
  let has_err = result.has_format_error || result.has_protocol_error
  let exit_code = if result.has_format_error {
    EXIT_INPUT
  } else if result.has_protocol_error {
    EXIT_PROTOCOL
  } else {
    EXIT_OK
  }
  if flags.contains("--json") {
    let envelope = if !has_err {
      replay_envelope_ok(data_json, diags_json)
    } else if result.has_format_error {
      replay_envelope_err(
        data_json, "ReplayFormatErrors", "one or more log lines were malformed; processed records are included in data",
        diags_json,
      )
    } else {
      replay_envelope_err(
        data_json, "ReplayProtocolErrors", "one or more frames violated protocol rules; processed records are included in data",
        diags_json,
      )
    }
    return { exit_code, stdout: envelope + "\n", stderr: "", }
  }
  let text = replay_text(result)
  if has_err {
    let err = if result.has_format_error {
      envelope_err(
        "replay", "ReplayFormatErrors", "one or more log lines were malformed; processed records follow",
      )
    } else {
      envelope_err(
        "replay", "ReplayProtocolErrors", "one or more frames violated protocol rules; processed records follow",
      )
    }
    { exit_code, stdout: text + "\n", stderr: err + "\n", }
  } else {
    ok_text(text)
  }
}

///|
fn replay_envelope_ok(data_json : String, diags_json : String) -> String {
  "{\"tool\":\"moonn2k\",\"version\":\"" +
  VERSION +
  "\",\"command\":\"replay\",\"ok\":true,\"data\":" +
  data_json +
  ",\"diagnostics\":" +
  diags_json +
  "}"
}

///|
fn replay_envelope_err(
  data_json : String,
  code : String,
  message : String,
  diags_json : String,
) -> String {
  "{\"tool\":\"moonn2k\",\"version\":\"" +
  VERSION +
  "\",\"command\":\"replay\",\"ok\":false,\"error\":{\"code\":" +
  json_string(code) +
  ",\"message\":" +
  json_string(message) +
  "},\"data\":" +
  data_json +
  ",\"diagnostics\":" +
  diags_json +
  "}"
}

///|
fn id8(v : UInt32) -> String {
  let hex_chars = "0123456789abcdef"
  let out = StringBuilder()
  for shift in [28, 24, 20, 16, 12, 8, 4, 0] {
    let nib = (v >> shift) & 0xFU
    match hex_chars.get_char(nib.reinterpret_as_int()) {
      Some(c) => out.write_char(c)
      None => out.write_char('?')
    }
  }
  out.to_string()
}

///|
fn opt_int_json(v : Int32?) -> String {
  match v {
    Some(x) => x.to_string()
    None => "null"
  }
}

///|
fn ints_json(items : Array[Int32]) -> String {
  let out = StringBuilder()
  out.write_string("[")
  for i, v in items {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(v.to_string())
  }
  out.write_string("]")
  out.to_string()
}

///|
fn u64s_json(items : Array[UInt64]) -> String {
  let out = StringBuilder()
  out.write_string("[")
  for i, v in items {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(u64_to_string(v))
  }
  out.write_string("]")
  out.to_string()
}

///|
fn opt_str_json(v : String?) -> String {
  match v {
    Some(s) => json_string(s)
    None => "null"
  }
}

///|
fn replay_diag_json(d : @replay.ReplayDiagnostic) -> String {
  "{\"line\":" +
  d.line.to_string() +
  ",\"at_us\":" +
  d.at_us.to_string() +
  ",\"interface\":" +
  json_string(d.interface) +
  ",\"code\":" +
  json_string(d.code) +
  ",\"message\":" +
  json_string(d.message) +
  ",\"pgn\":" +
  d.pgn.to_string() +
  ",\"source\":" +
  d.source.to_string() +
  ",\"destination\":" +
  opt_int_json(d.destination) +
  ",\"lines\":" +
  ints_json(d.lines) +
  ",\"sequence_id\":" +
  d.sequence_id.to_string() +
  ",\"frame_index\":" +
  d.frame_index.to_string() +
  ",\"expected_frames\":" +
  opt_int_json(d.expected_frames) +
  ",\"received_frames\":" +
  ints_json(d.received_frames) +
  ",\"missing_frames\":" +
  ints_json(d.missing_frames) +
  "}"
}

///|
fn replay_diags_json(ds : Array[@replay.ReplayDiagnostic]) -> String {
  let out = StringBuilder()
  out.write_string("[")
  for i, d in ds {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(replay_diag_json(d))
  }
  out.write_string("]")
  out.to_string()
}

///|
fn replay_message_json(m : @replay.ReplayMessage) -> String {
  let transport = match m.transport {
    @message.SingleFrame => "single-frame"
    @message.FastPacket => "fast-packet"
  }
  let mut name_json = "null"
  let mut fields_json = "{}"
  let mut raw_fields_json = "{}"
  let mut unknown = m.is_unknown
  match m.decoded {
    Some(Known(pgn=_, name~, fields~)) => {
      name_json = json_string(name)
      let (f, rf) = field_json(fields)
      fields_json = f
      raw_fields_json = rf
    }
    Some(Unknown(_)) => unknown = true
    None => ()
  }
  let out = StringBuilder()
  out.write_string(
    "{\"index\":" +
    m.index.to_string() +
    ",\"line\":" +
    m.line.to_string() +
    ",\"at_us\":" +
    m.at_us.to_string() +
    ",\"interface\":" +
    json_string(m.interface) +
    ",\"can_id\":\"" +
    id8(m.can_id) +
    "\",\"pgn\":" +
    m.pgn.to_string() +
    ",\"source\":" +
    m.source.to_string() +
    ",\"destination\":" +
    opt_int_json(m.destination) +
    ",\"transport\":\"" +
    transport +
    "\",\"name\":" +
    name_json +
    ",\"payload_hex\":\"" +
    @frame.bytes_to_hex(m.payload) +
    "\",\"unknown\":" +
    unknown.to_string() +
    ",\"fields\":" +
    fields_json +
    ",\"raw_fields\":" +
    raw_fields_json +
    ",\"lines\":" +
    ints_json(m.lines) +
    ",\"frame_lines\":[",
  )
  for i, pair in m.frame_lines {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(
      "{\"counter\":" +
      pair.0.to_string() +
      ",\"line\":" +
      pair.1.to_string() +
      "}",
    )
  }
  out.write_string(
    "],\"first_us\":" +
    m.first_us.to_string() +
    ",\"completed_us\":" +
    m.completed_us.to_string(),
  )
  match (m.decode_code, m.decode_message) {
    (Some(code), Some(message)) =>
      out.write_string(
        ",\"error\":{\"code\":" +
        json_string(code) +
        ",\"message\":" +
        json_string(message) +
        "}",
      )
    _ => ()
  }
  out.write_string("}")
  out.to_string()
}

///|
fn messages_json(ms : Array[@replay.ReplayMessage]) -> String {
  let out = StringBuilder()
  out.write_string("[")
  for i, m in ms {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(replay_message_json(m))
  }
  out.write_string("]")
  out.to_string()
}

///|
fn address_claim_json(a : @replay.AddressClaimObservation) -> String {
  "{\"line\":" +
  a.line.to_string() +
  ",\"at_us\":" +
  a.at_us.to_string() +
  ",\"payload_hex\":" +
  json_string(a.payload_hex) +
  ",\"unique_number\":" +
  u64_to_string(a.unique_number) +
  ",\"manufacturer_code\":" +
  u64_to_string(a.manufacturer_code) +
  ",\"device_function\":" +
  u64_to_string(a.device_function) +
  ",\"device_class\":" +
  u64_to_string(a.device_class) +
  ",\"industry_group\":" +
  u64_to_string(a.industry_group) +
  ",\"system_instance\":" +
  u64_to_string(a.system_instance) +
  ",\"arbitrary_address_capable\":" +
  a.arbitrary_address_capable.to_string() +
  "}"
}

///|
fn product_info_json(p : @replay.ProductInfoObservation) -> String {
  "{\"lines\":" +
  ints_json(p.lines) +
  ",\"at_us\":" +
  p.at_us.to_string() +
  ",\"payload_hex\":" +
  json_string(p.payload_hex) +
  ",\"model_id\":" +
  json_string(p.model_id) +
  ",\"serial_code\":" +
  json_string(p.serial_code) +
  ",\"software_version\":" +
  json_string(p.software_version) +
  ",\"model_version\":" +
  json_string(p.model_version) +
  ",\"product_code\":" +
  u64_to_string(p.product_code) +
  "}"
}

///|
fn pgn_list_json(p : @replay.PgnListObservation) -> String {
  "{\"lines\":" +
  ints_json(p.lines) +
  ",\"at_us\":" +
  p.at_us.to_string() +
  ",\"function_code\":" +
  u64_to_string(p.function_code) +
  ",\"function_name\":" +
  opt_str_json(p.function_name) +
  ",\"pgns\":" +
  u64s_json(p.pgns) +
  ",\"valid\":" +
  p.valid.to_string() +
  "}"
}

///|
fn replay_device_json(d : @replay.ReplayDevice) -> String {
  let out = StringBuilder()
  out.write_string(
    "{\"interface\":" +
    json_string(d.interface) +
    ",\"source\":" +
    d.source.to_string() +
    ",\"identity_conflict\":" +
    d.identity_conflict.to_string() +
    ",\"address_claims\":[",
  )
  for i, a in d.address_claims {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(address_claim_json(a))
  }
  out.write_string("],\"product_infos\":[")
  for i, p in d.product_infos {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(product_info_json(p))
  }
  out.write_string("],\"pgn_lists\":[")
  for i, p in d.pgn_lists {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(pgn_list_json(p))
  }
  out.write_string(
    "],\"declared_tx\":" +
    ints_json(d.declared_tx) +
    ",\"declared_rx\":" +
    ints_json(d.declared_rx) +
    ",\"observed_tx\":" +
    ints_json(d.observed_tx) +
    "}",
  )
  out.to_string()
}

///|
fn devices_json(ds : Array[@replay.ReplayDevice]) -> String {
  let out = StringBuilder()
  out.write_string("[")
  for i, d in ds {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(replay_device_json(d))
  }
  out.write_string("]")
  out.to_string()
}

///|
fn replay_request_json(r : @replay.RequestRecord) -> String {
  let correlation = if r.status == "matched" {
    "time-associated broadcast product information; causal delivery is not claimed"
  } else {
    ""
  }
  "{\"line\":" +
  r.line.to_string() +
  ",\"at_us\":" +
  r.at_us.to_string() +
  ",\"interface\":" +
  json_string(r.interface) +
  ",\"requester\":" +
  r.requester.to_string() +
  ",\"responder\":" +
  r.responder.to_string() +
  ",\"target_pgn\":" +
  r.target_pgn.to_string() +
  ",\"directed\":" +
  r.directed.to_string() +
  ",\"eligible\":" +
  r.eligible.to_string() +
  ",\"order\":" +
  r.order.to_string() +
  ",\"status\":" +
  json_string(r.status) +
  ",\"reason\":" +
  json_string(r.reason) +
  ",\"reply_lines\":" +
  ints_json(r.reply_lines) +
  ",\"product_line\":" +
  opt_int_json(r.product_line) +
  ",\"control\":" +
  r.control.to_string() +
  ",\"control_name\":" +
  opt_str_json(r.control_name) +
  ",\"suspicious_lines\":" +
  ints_json(r.suspicious_lines) +
  ",\"window_end_us\":" +
  r.window_end_us.to_string() +
  ",\"correlation\":" +
  json_string(correlation) +
  "}"
}

///|
fn requests_json(rs : Array[@replay.RequestRecord]) -> String {
  let out = StringBuilder()
  out.write_string("[")
  for i, r in rs {
    if i > 0 {
      out.write_string(",")
    }
    out.write_string(replay_request_json(r))
  }
  out.write_string("]")
  out.to_string()
}

///|
fn replay_data_json(result : @replay.ReplayResult) -> String {
  "{\"line_count\":" +
  result.line_count.to_string() +
  ",\"valid_records\":" +
  result.valid_records.to_string() +
  ",\"error_records\":" +
  result.error_records.to_string() +
  ",\"end_time_us\":" +
  result.end_time_us.to_string() +
  ",\"has_format_error\":" +
  result.has_format_error.to_string() +
  ",\"has_protocol_error\":" +
  result.has_protocol_error.to_string() +
  ",\"messages\":" +
  messages_json(result.messages) +
  ",\"devices\":" +
  devices_json(result.devices) +
  ",\"requests\":" +
  requests_json(result.requests) +
  ",\"diagnostics\":" +
  replay_diags_json(result.diagnostics) +
  "}"
}

///|
fn replay_text(result : @replay.ReplayResult) -> String {
  let out = StringBuilder()
  for m in result.messages {
    let name = match m.decoded {
      Some(Known(pgn=_, name~, ..)) => name
      Some(Unknown(_)) => "unknown"
      None => "decode-error"
    }
    out.write_string(
      "message line=" +
      m.line.to_string() +
      " pgn=" +
      m.pgn.to_string() +
      " name=" +
      name +
      " payload=" +
      @frame.bytes_to_hex(m.payload) +
      "\n",
    )
  }
  for d in result.devices {
    out.write_string(
      "device " +
      d.interface +
      " source=" +
      d.source.to_string() +
      " declared_tx=" +
      ints_json(d.declared_tx) +
      " declared_rx=" +
      ints_json(d.declared_rx) +
      " observed_tx=" +
      ints_json(d.observed_tx) +
      " conflict=" +
      d.identity_conflict.to_string() +
      "\n",
    )
  }
  for r in result.requests {
    out.write_string(
      "request line=" +
      r.line.to_string() +
      " requester=" +
      r.requester.to_string() +
      " responder=" +
      r.responder.to_string() +
      " target=" +
      r.target_pgn.to_string() +
      " status=" +
      r.status +
      " reply_lines=" +
      ints_json(r.reply_lines) +
      "\n",
    )
  }
  for g in result.diagnostics {
    out.write_string(
      "diagnostic line=" +
      g.line.to_string() +
      " code=" +
      g.code +
      " " +
      g.message +
      "\n",
    )
  }
  out.to_string()
}
