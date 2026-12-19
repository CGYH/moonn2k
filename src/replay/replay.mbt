// Pure-MoonBit log replay, reassembly evidence, device summary and ISO
// request correlation.
//
// No file, network, hardware or wall-clock access: lines and timestamps are
// injected by the caller. The core only depends on the other pure packages.

///|
/// Replay policy. The timeout and request window are project choices, not
/// standard constants.
#derive(@debug.Debug)
pub(all) struct ReplayConfig {
  /// Reassembly inactivity timeout, counted from the last accepted frame.
  timeout_ms : Int32
  /// Directed ISO Request -> Product Information observation window.
  /// Left-closed, right-open: [request_time, request_time + window).
  request_window_ms : Int64
  max_sessions : Int32
  max_staged_frames : Int32
  tombstone_capacity : Int32
}

///|
/// Default policy: 1000 ms fragment timeout, 2000 ms request window,
/// 32 sessions/staged frames, 16 tombstones.
pub fn ReplayConfig::default() -> ReplayConfig {
  {
    timeout_ms: 1000,
    request_window_ms: 2000L,
    max_sessions: 32,
    max_staged_frames: 32,
    tombstone_capacity: 16,
  }
}

///|
/// One diagnostic with structured context. Line 0 marks an event not tied
/// to a physical line (timeout, EOF snapshot).
#derive(@debug.Debug)
pub(all) struct ReplayDiagnostic {
  line : Int32
  at_us : Int64
  interface : String
  code : String
  message : String
  pgn : Int32
  source : Int32
  sequence_id : Int32
  frame_index : Int32
  destination : Int32?
  /// Physical evidence lines, distinct from zero-based fragment counters.
  lines : Array[Int32]
  expected_frames : Int32?
  received_frames : Array[Int32]
  missing_frames : Array[Int32]
}

///|
fn diag_basic(
  line : Int32,
  at_us : Int64,
  interface : String,
  code : String,
  message : String,
) -> ReplayDiagnostic {
  {
    line,
    at_us,
    interface,
    code,
    message,
    pgn: -1,
    source: -1,
    sequence_id: -1,
    frame_index: -1,
    destination: None,
    lines: if line > 0 {
      [line]
    } else {
      []
    },
    expected_frames: None,
    received_frames: [],
    missing_frames: [],
  }
}

///|
/// One delivered message with its evidence lines.
#derive(@debug.Debug)
pub(all) struct ReplayMessage {
  /// Delivery order index (0-based).
  index : Int32
  /// Completion line for Fast Packet, or the frame line for single-frame.
  line : Int32
  at_us : Int64
  interface : String
  can_id : UInt32
  pgn : Int32
  source : Int32
  destination : Int32?
  transport : @message.Transport
  payload : Bytes
  /// Decoded result; None when a known-PGN decode failed.
  decoded : @registry.DecodedMessage?
  decode_code : String?
  decode_message : String?
  /// True when the PGN is not in the registry (raw passthrough).
  is_unknown : Bool
  /// All contributing physical line numbers, ascending and unique.
  lines : Array[Int32]
  /// (frame counter, physical line) pairs, ascending by counter.
  frame_lines : Array[(Int32, Int32)]
  /// Earliest contributing fragment time (may be before the first frame).
  first_us : Int64
  /// Time the complete payload became available (last needed frame).
  completed_us : Int64
}

///|
/// One ISO Address Claim observation (PGN 60928).
#derive(@debug.Debug)
pub(all) struct AddressClaimObservation {
  line : Int32
  at_us : Int64
  payload_hex : String
  unique_number : UInt64
  manufacturer_code : UInt64
  device_function : UInt64
  device_class : UInt64
  industry_group : UInt64
  system_instance : UInt64
  arbitrary_address_capable : Bool
}

///|
/// One Product Information observation (PGN 126996).
#derive(@debug.Debug)
pub(all) struct ProductInfoObservation {
  lines : Array[Int32]
  at_us : Int64
  payload_hex : String
  model_id : String
  serial_code : String
  software_version : String
  model_version : String
  product_code : UInt64
}

///|
/// One PGN List observation (PGN 126464). `valid` only for Function Code
/// 0 (transmit) or 1 (receive); an invalid/unknown code preserves the raw
/// value but is never counted in declared_tx/declared_rx.
#derive(@debug.Debug)
pub(all) struct PgnListObservation {
  lines : Array[Int32]
  at_us : Int64
  function_code : UInt64
  function_name : String?
  pgns : Array[UInt64]
  valid : Bool
}

///|
/// Device summary keyed by (interface, source address).
#derive(@debug.Debug)
pub(all) struct ReplayDevice {
  interface : String
  source : Int32
  address_claims : Array[AddressClaimObservation]
  product_infos : Array[ProductInfoObservation]
  pgn_lists : Array[PgnListObservation]
  declared_tx : Array[Int32]
  declared_rx : Array[Int32]
  observed_tx : Array[Int32]
  mut identity_conflict : Bool
}

///|
/// ISO Request / product-information correlation record.
#derive(@debug.Debug)
pub(all) struct RequestRecord {
  line : Int32
  at_us : Int64
  interface : String
  requester : Int32
  responder : Int32
  target_pgn : Int32
  directed : Bool
  eligible : Bool
  /// Delivery order index of the request message (same-time tie break).
  order : Int32
  mut status : String
  mut reason : String
  reply_lines : Array[Int32]
  mut product_line : Int32?
  mut control : Int32
  mut control_name : String?
  suspicious_lines : Array[Int32]
  window_end_us : Int64
}

///|
/// Final replay output consumed by the CLI and tests.
#derive(@debug.Debug)
pub(all) struct ReplayResult {
  messages : Array[ReplayMessage]
  devices : Array[ReplayDevice]
  requests : Array[RequestRecord]
  diagnostics : Array[ReplayDiagnostic]
  line_count : Int32
  valid_records : Int32
  error_records : Int32
  end_time_us : Int64
  has_format_error : Bool
  has_protocol_error : Bool
}

///|
#derive(Eq, Hash)
pub(all) struct SessionKey {
  interface : String
  pgn : Int32
  source : Int32
  destination : Int32
  sequence_id : Int32
}

///|
pub(all) struct FrameTrace {
  line : Int32
  at_us : Int64
}

///|
pub(all) struct SessionTrace {
  frames : Map[Int32, FrameTrace]
}

///|
pub(all) struct ProductEvent {
  msg_index : Int32
  interface : String
  source : Int32
  completed_us : Int64
  first_us : Int64
  completion_line : Int32
  lines : Array[Int32]
}

///|
pub(all) struct AckEvent {
  line : Int32
  at_us : Int64
  interface : String
  sender : Int32
  destination : Int32
  control : Int32
  target_pgn : Int32
}

///|
/// Stateful replay session. Time is injected through record timestamps or
/// explicit `advance_to` calls; EOF never advances time by itself.
pub struct Replay {
  config : ReplayConfig
  reg : @registry.Registry
  reassemblers : Map[String, @fast_packet.FastPacketReassembler]
  traces : Map[SessionKey, SessionTrace]
  mut last_seen_us : Int64
  mut end_us : Int64
  mut line_count : Int32
  mut valid_records : Int32
  mut error_records : Int32
  mut has_format_error : Bool
  mut has_protocol_error : Bool
  messages : Array[ReplayMessage]
  diagnostics : Array[ReplayDiagnostic]
  devices : Array[ReplayDevice]
  requests : Array[RequestRecord]
  products : Array[ProductEvent]
  acks : Array[AckEvent]
  mut finished : ReplayResult?
}

///|
pub fn Replay::new(config : ReplayConfig) -> Replay {
  {
    config,
    reg: @pgn.default_registry(),
    reassemblers: Map([]),
    traces: Map([]),
    last_seen_us: 0L,
    end_us: 0L,
    line_count: 0,
    valid_records: 0,
    error_records: 0,
    has_format_error: false,
    has_protocol_error: false,
    messages: [],
    diagnostics: [],
    devices: [],
    requests: [],
    products: [],
    acks: [],
    finished: None,
  }
}

///|
/// Feed one physical line (1-based line number). Empty lines and malformed
/// records are skipped without touching reassembly state or time.
pub fn Replay::ingest_line(self : Replay, text : String, line : Int32) -> Unit {
  if self.finished is Some(_) {
    return
  }
  self.line_count = self.line_count + 1
  match parse_log_line(text, line) {
    Empty => ()
    Error(code~, message~) => {
      self.error_records = self.error_records + 1
      self.has_format_error = true
      self.diagnostics.push(
        diag_basic(line, self.last_seen_us, "", code, message),
      )
    }
    Record(rec) => self.process_record(rec)
  }
}

///|
/// Explicitly advance virtual time (for tests or after a partial log).
/// Time never goes backward; advancing at least the timeout expires all
/// sessions through the normal timeout path.
pub fn Replay::advance_to(self : Replay, now_us : Int64) -> Unit {
  if self.finished is Some(_) || now_us < self.last_seen_us {
    return
  }
  self.last_seen_us = now_us
  self.end_us = now_us
  self.expire_all(now_us)
}

///|
fn Replay::reassembler_for(
  self : Replay,
  interface : String,
) -> @fast_packet.FastPacketReassembler {
  match self.reassemblers.get(interface) {
    Some(r) => r
    None => {
      let r = @fast_packet.FastPacketReassembler::new({
        timeout_ms: self.config.timeout_ms,
        max_sessions: self.config.max_sessions,
        max_staged_frames: self.config.max_staged_frames,
        tombstone_capacity: self.config.tombstone_capacity,
      })
      self.reassemblers.set(interface, r)
      r
    }
  }
}

///|
fn Replay::trace_for(self : Replay, key : SessionKey) -> SessionTrace {
  match self.traces.get(key) {
    Some(t) => t
    None => {
      let t = { frames: Map([]), }
      self.traces.set(key, t)
      t
    }
  }
}

///|
fn Replay::evidence(self : Replay, key : SessionKey) -> Array[Int32] {
  let lines = []
  if self.traces.get(key) is Some(tr) {
    for _, frame in tr.frames {
      lines.push(frame.line)
    }
  }
  finalize_lines(lines)
}

///|
fn Replay::expire_all(self : Replay, now_us : Int64) -> Unit {
  let names : Array[String] = []
  for name, _ in self.reassemblers {
    names.push(name)
  }
  names.sort_by(fn(a, b) { if a < b { -1 } else if a > b { 1 } else { 0 } })
  for name in names {
    let re = match self.reassemblers.get(name) {
      Some(r) => r
      None => continue
    }
    let expired = re.expire_us(now_us)
    for e in expired {
      if e.is_tombstone {
        // Completion tombstones ageing out are not packet loss.
        let d = diag_basic(
          0,
          self.last_seen_us,
          name,
          "TombstoneExpired",
          "completion tombstone aged out (not packet loss)",
        )
        let d2 = {
          ..d,
          pgn: e.pgn,
          destination: e.destination,
          source: e.source,
          sequence_id: e.sequence_id,
        }
        self.diagnostics.push(d2)
      } else {
        let key : SessionKey = {
          interface: name,
          pgn: e.pgn,
          source: e.source,
          destination: e.destination.unwrap_or(-1),
          sequence_id: e.sequence_id,
        }
        let lines = self.evidence(key)
        self.traces.remove(key)
        let msg = session_state_message(
          e.expected_frames,
          e.received_frames,
          e.missing_frames,
        )
        let d = diag_basic(
          0,
          self.last_seen_us,
          name,
          "SessionTimeout",
          "incomplete Fast Packet session timed out: " + msg,
        )
        self.diagnostics.push({
          ..d,
          pgn: e.pgn,
          destination: e.destination,
          source: e.source,
          sequence_id: e.sequence_id,
          lines,
          expected_frames: e.expected_frames,
          received_frames: e.received_frames,
          missing_frames: e.missing_frames,
        })
      }
    }
  }
}

///|
fn ints_to_text(items : Array[Int32]) -> String {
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
fn session_state_message(
  expected : Int32?,
  received : Array[Int32],
  missing : Array[Int32],
) -> String {
  match expected {
    Some(n) =>
      "expected_frames=" +
      n.to_string() +
      " received_frames=" +
      ints_to_text(received) +
      " missing_frames=" +
      ints_to_text(missing)
    None =>
      "expected_frames unknown (no first frame seen) observed_frames=" +
      ints_to_text(received)
  }
}

///|
fn Replay::process_record(self : Replay, rec : LogRecord) -> Unit {
  if rec.at_us < self.last_seen_us {
    self.error_records = self.error_records + 1
    self.has_format_error = true
    self.diagnostics.push(
      diag_basic(
        rec.line,
        self.last_seen_us,
        rec.interface,
        "BackwardTime",
        "timestamp " +
        rec.at_us.to_string() +
        " us predates previous record " +
        self.last_seen_us.to_string() +
        " us",
      ),
    )
    return
  }
  self.valid_records = self.valid_records + 1
  self.advance_to(rec.at_us)
  self.ingest_record(rec)
}

///|
fn Replay::ingest_record(self : Replay, rec : LogRecord) -> Unit {
  let pgn = rec.id.pgn().value
  let meta = self.reg.lookup(pgn)
  let is_fast = match meta {
    Some(m) => m.transport is @registry.FastPacket
    None => false
  }
  if is_fast {
    self.ingest_fast(rec)
  } else {
    // Single-frame known PGN or unknown PGN passthrough. Unknown PGNs are
    // carried as raw single-frame records (no transport guess from length).
    let msg = @message.Message::make(
      rec.id,
      rec.frame.data,
      transport=@message.SingleFrame,
      source_frame_count=1,
    ) catch {
      e => {
        self.has_protocol_error = true
        self.emit_error_diag(rec, e)
        return
      }
    }
    self.record_message(
      rec,
      msg,
      [rec.line],
      [(0, rec.line)],
      rec.at_us,
      rec.at_us,
    )
  }
}

///|
fn Replay::restart_trace(
  self : Replay,
  key : SessionKey,
  rec : LogRecord,
  prev : @fast_packet.SessionInfo,
) -> Unit {
  let lines = self.evidence(key)
  let received = []
  if self.traces.get(key) is Some(tr) {
    for counter, _ in tr.frames {
      received.push(counter)
    }
  }
  received.sort_by(fn(a, b) { a - b })
  self.traces.remove(key)
  let d = diag_basic(
    rec.line,
    rec.at_us,
    rec.interface,
    "SessionRestarted",
    "a different first frame replaced the pending transfer",
  )
  self.diagnostics.push({
    ..d,
    lines,
    pgn: key.pgn,
    source: key.source,
    destination: prev.destination,
    sequence_id: key.sequence_id,
    frame_index: 0,
    expected_frames: prev.expected_frames,
    received_frames: received,
  })
}

///|
fn Replay::ingest_fast(self : Replay, rec : LogRecord) -> Unit {
  let id = rec.id
  let pgn = id.pgn().value
  let source = id.source()
  let dest = match id.destination() {
    Some(d) => d
    None => -1
  }
  let data = rec.frame.data
  let b0 = if data.length() > 0 { data.at(0).to_int() } else { 0 }
  let seq = (b0 >> 5) & 7
  let counter = b0 & 0x1F
  let key : SessionKey = {
    interface: rec.interface,
    pgn,
    source,
    destination: dest,
    sequence_id: seq,
  }
  let re = self.reassembler_for(rec.interface)
  let event = re.ingest_us(rec.frame, rec.at_us)
  for notice in re.last_notices() {
    match notice {
      InvalidStagedFrame(index, reason) => {
        let trace = self.trace_for(key)
        let ft = trace.frames
          .get(index)
          .unwrap_or({ line: rec.line, at_us: rec.at_us, })
        trace.frames.remove(index)
        self.has_protocol_error = true
        let d = diag_basic(
          ft.line,
          ft.at_us,
          rec.interface,
          "UnexpectedFastFrame",
          reason,
        )
        self.diagnostics.push({
          ..d,
          pgn,
          source,
          destination: id.destination(),
          sequence_id: seq,
          frame_index: index,
        })
      }
      RestartedBeforeCompletion(prev) => self.restart_trace(key, rec, prev)
      TombstoneEvicted(old_pgn, old_src, old_dst, old_seq) => {
        let d = diag_basic(
          rec.line,
          rec.at_us,
          rec.interface,
          "TombstoneEvicted",
          "completion history at capacity, oldest entry removed",
        )
        self.diagnostics.push({
          ..d,
          pgn: old_pgn,
          source: old_src,
          destination: old_dst,
          sequence_id: old_seq,
        })
      }
    }
  }
  match event {
    Accepted(_) => {
      let tr = self.trace_for(key)
      if tr.frames.get(counter) is None {
        tr.frames.set(counter, { line: rec.line, at_us: rec.at_us, })
      }
    }
    Completed(msg) => {
      let tr = self.trace_for(key)
      tr.frames.set(counter, { line: rec.line, at_us: rec.at_us, })
      // Keep only counters that belong to the delivered transfer; this also
      // drops stale traces when a one-frame small transfer completed on a
      // restarted session.
      let frame_lines : Array[(Int32, Int32)] = []
      let lines : Array[Int32] = []
      let mut first_us = rec.at_us
      for i in 0..<msg.source_frame_count {
        match tr.frames.get(i) {
          Some(ft) => {
            frame_lines.push((i, ft.line))
            lines.push(ft.line)
            if ft.at_us < first_us {
              first_us = ft.at_us
            }
          }
          None => ()
        }
      }
      lines.sort_by(fn(a, b) { a - b })
      let unique_lines = dedup_sorted_ints(lines)
      self.traces.remove(key)
      self.record_message(
        rec,
        msg,
        unique_lines,
        frame_lines,
        first_us,
        rec.at_us,
      )
      let d = diag_basic(
        rec.line,
        rec.at_us,
        rec.interface,
        "SessionCompleted",
        "Fast Packet session completed: " +
        "expected_frames=" +
        msg.source_frame_count.to_string() +
        " evidence_lines=" +
        ints_to_text(unique_lines),
      )
      self.diagnostics.push({
        ..d,
        pgn,
        source,
        destination: id.destination(),
        sequence_id: seq,
        expected_frames: Some(msg.source_frame_count),
        lines: unique_lines,
        received_frames: frame_lines.map(fn(pair) { pair.0 }),
      })
    }
    IgnoredDuplicate(d) => {
      let item = diag_basic(
        rec.line,
        rec.at_us,
        rec.interface,
        d.code,
        d.message,
      )
      self.diagnostics.push({
        ..item,
        pgn,
        source,
        destination: id.destination(),
        sequence_id: seq,
        frame_index: counter,
      })
    }
    Rejected(e) => {
      self.has_protocol_error = true
      let item = diag_basic(
        rec.line,
        rec.at_us,
        rec.interface,
        e.code(),
        e.message(),
      )
      self.diagnostics.push({
        ..item,
        pgn,
        source,
        destination: id.destination(),
        sequence_id: seq,
        frame_index: counter,
      })
    }
    Restarted(prev) => {
      self.restart_trace(key, rec, prev)
      self.trace_for(key).frames.set(counter, {
        line: rec.line,
        at_us: rec.at_us,
      })
    }
  }
}

///|
fn dedup_sorted_ints(items : Array[Int32]) -> Array[Int32] {
  let out : Array[Int32] = []
  for v in items {
    if out.length() == 0 || out[out.length() - 1] != v {
      out.push(v)
    }
  }
  out
}

///|
fn Replay::emit_error_diag(
  self : Replay,
  rec : LogRecord,
  e : @protocol.ProtocolError,
) -> Unit {
  let item = diag_basic(
    rec.line,
    rec.at_us,
    rec.interface,
    e.code(),
    e.message(),
  )
  self.diagnostics.push(item)
}

///|
/// Record a delivered message, attach device/request events and decode it.
fn Replay::record_message(
  self : Replay,
  rec : LogRecord,
  msg : @message.Message,
  lines : Array[Int32],
  frame_lines : Array[(Int32, Int32)],
  first_us : Int64,
  completed_us : Int64,
) -> Unit {
  let idx = self.messages.length()
  let pgn = msg.pgn.value
  let source = rec.id.source()
  let mut decoded : @registry.DecodedMessage? = None
  let mut decode_code : String? = None
  let mut decode_message : String? = None
  try {
    decoded = Some(self.reg.decode(msg))
  } catch {
    e => {
      self.has_protocol_error = true
      decode_code = Some(e.code())
      decode_message = Some(e.message())
      let item = diag_basic(
        rec.line,
        rec.at_us,
        rec.interface,
        e.code(),
        e.message(),
      )
      self.diagnostics.push({
        ..item,
        pgn,
        source,
        destination: rec.id.destination(),
        lines,
      })
    }
  }
  let is_unknown = match decoded {
    Some(Unknown(_)) => true
    _ => false
  }
  self.messages.push({
    index: idx,
    line: rec.line,
    at_us: rec.at_us,
    interface: rec.interface,
    can_id: rec.id.to_raw(),
    pgn,
    source,
    destination: rec.id.destination(),
    transport: msg.transport,
    payload: msg.payload,
    decoded,
    decode_code,
    decode_message,
    is_unknown,
    lines,
    frame_lines,
    first_us,
    completed_us,
  })
  // A malformed known payload remains inspectable but supplies no device evidence.
  if decoded is None {
    return
  }
  // Device observed transmission: every delivered message counts, including
  // unknown PGN passthrough; incomplete fragments never reach this point.
  self.add_observed_tx(rec.interface, source, pgn)
  match decoded {
    Some(Known(pgn=126996, fields~, ..)) =>
      self.on_product(idx, rec, lines, first_us, completed_us, fields)
    Some(Known(pgn=126992, ..)) | Some(Known(pgn=126993, ..)) => ()
    Some(Known(pgn=126464, fields~, ..)) => self.on_pgn_list(rec, lines, fields)
    Some(Known(pgn=60928, fields~, ..)) => self.on_address_claim(rec, fields)
    Some(Known(pgn=59904, fields~, ..)) => self.on_iso_request(idx, rec, fields)
    Some(Known(pgn=59392, fields~, ..)) => self.on_iso_ack(rec, fields)
    _ => ()
  }
}

///|
fn finalize_lines(lines : Array[Int32]) -> Array[Int32] {
  let copy : Array[Int32] = []
  for v in lines {
    copy.push(v)
  }
  copy.sort_by(fn(a, b) { a - b })
  dedup_sorted_ints(copy)
}

///|
// Device observations carry wire codes. Restore the declared missing code
// when the typed field uses NotAvailable instead of an integer.
fn raw_u64(v : @codec.FieldValue, unknown~ : UInt64 = 0UL) -> UInt64 {
  match v {
    @codec.NotAvailable => unknown
    @codec.Unsigned(r) => r
    @codec.Physical(r, _, _) => r
    @codec.Lookup(r, _) => r
    @codec.Bits(r) => r
    @codec.Signed(x) => x.reinterpret_as_uint64()
    @codec.SignedPhysical(x, _, _) => x.reinterpret_as_uint64()
    @codec.OutOfRangeValue(r) => r
    @codec.ReservedValue(r) => r
    _ => 0UL
  }
}

///|
fn text_of(v : @codec.FieldValue) -> String {
  match v {
    @codec.Text(s) => s
    _ => ""
  }
}

///|
fn find_field(
  fields : Array[(String, @codec.FieldValue)],
  name : String,
) -> @codec.FieldValue? {
  for pair in fields {
    if pair.0 == name {
      return Some(pair.1)
    }
  }
  None
}

///|
fn Replay::device_for(
  self : Replay,
  interface : String,
  source : Int32,
) -> ReplayDevice {
  for d in self.devices {
    if d.interface == interface && d.source == source {
      return d
    }
  }
  let d : ReplayDevice = {
    interface,
    source,
    address_claims: [],
    product_infos: [],
    pgn_lists: [],
    declared_tx: [],
    declared_rx: [],
    observed_tx: [],
    identity_conflict: false,
  }
  self.devices.push(d)
  d
}

///|
fn Replay::add_observed_tx(
  self : Replay,
  interface : String,
  source : Int32,
  pgn : Int32,
) -> Unit {
  let dev = self.device_for(interface, source)
  for existing in dev.observed_tx {
    if existing == pgn {
      return
    }
  }
  dev.observed_tx.push(pgn)
  dev.observed_tx.sort_by(fn(a, b) { a - b })
}

///|
fn Replay::on_product(
  self : Replay,
  idx : Int32,
  rec : LogRecord,
  lines : Array[Int32],
  first_us : Int64,
  completed_us : Int64,
  fields : Array[(String, @codec.FieldValue)],
) -> Unit {
  let dev = self.device_for(rec.interface, rec.id.source())
  let model_id = match find_field(fields, "Model ID") {
    Some(v) => text_of(v)
    None => ""
  }
  let serial = match find_field(fields, "Model Serial Code") {
    Some(v) => text_of(v)
    None => ""
  }
  let sw = match find_field(fields, "Software Version Code") {
    Some(v) => text_of(v)
    None => ""
  }
  let mv = match find_field(fields, "Model Version") {
    Some(v) => text_of(v)
    None => ""
  }
  let product_code = match find_field(fields, "Product Code") {
    Some(v) => raw_u64(v, unknown=65535UL)
    None => 0UL
  }
  dev.product_infos.push({
    lines: finalize_lines(lines),
    at_us: completed_us,
    payload_hex: @frame.bytes_to_hex(self.messages[idx].payload),
    model_id,
    serial_code: serial,
    software_version: sw,
    model_version: mv,
    product_code,
  })
  self.products.push({
    msg_index: idx,
    interface: rec.interface,
    source: rec.id.source(),
    completed_us,
    first_us,
    completion_line: rec.line,
    lines: finalize_lines(lines),
  })
}

///|
fn Replay::on_pgn_list(
  self : Replay,
  rec : LogRecord,
  lines : Array[Int32],
  fields : Array[(String, @codec.FieldValue)],
) -> Unit {
  let dev = self.device_for(rec.interface, rec.id.source())
  let mut fc_code : UInt64 = 255UL
  let mut fc_name : String? = None
  match find_field(fields, "Function Code") {
    Some(@codec.Lookup(raw, name)) => {
      fc_code = raw
      fc_name = name
    }
    Some(@codec.NotAvailable) => {
      fc_code = 255UL
      fc_name = None
    }
    Some(v) => {
      fc_code = raw_u64(v)
      fc_name = None
    }
    None => ()
  }
  let entries : Array[UInt64] = match find_field(fields, "PGN list") {
    Some(@codec.PgnList(items)) => items
    _ => []
  }
  let valid = fc_code == 0UL || fc_code == 1UL
  dev.pgn_lists.push({
    lines: finalize_lines(lines),
    at_us: rec.at_us,
    function_code: fc_code,
    function_name: fc_name,
    pgns: entries.copy(),
    valid,
  })
  if valid {
    let as_i32 : Array[Int32] = []
    for e in entries {
      as_i32.push(e.to_int())
    }
    if fc_code == 0UL {
      dev.declared_tx.clear()
      for v in as_i32 {
        dev.declared_tx.push(v)
      }
    } else {
      dev.declared_rx.clear()
      for v in as_i32 {
        dev.declared_rx.push(v)
      }
    }
  }
}

///|
fn Replay::on_address_claim(
  self : Replay,
  rec : LogRecord,
  fields : Array[(String, @codec.FieldValue)],
) -> Unit {
  let dev = self.device_for(rec.interface, rec.id.source())
  let unique_number = match find_field(fields, "Unique Number") {
    Some(v) => raw_u64(v, unknown=2097151UL)
    None => 0UL
  }
  let manufacturer_code = match find_field(fields, "Manufacturer Code") {
    Some(v) => raw_u64(v, unknown=2047UL)
    None => 0UL
  }
  let device_function = match find_field(fields, "Device Function") {
    Some(v) => raw_u64(v, unknown=255UL)
    None => 0UL
  }
  let device_class = match find_field(fields, "Device Class") {
    Some(v) => raw_u64(v, unknown=127UL)
    None => 0UL
  }
  let industry_group = match find_field(fields, "Industry Group") {
    Some(v) => raw_u64(v, unknown=7UL)
    None => 0UL
  }
  let system_instance = match find_field(fields, "System Instance") {
    Some(v) => raw_u64(v, unknown=15UL)
    None => 0UL
  }
  let capable = match find_field(fields, "Arbitrary address capable") {
    Some(@codec.Lookup(raw, _)) => raw == 1UL
    Some(v) => raw_u64(v) == 1UL
    None => false
  }
  dev.address_claims.push({
    line: rec.line,
    at_us: rec.at_us,
    payload_hex: @frame.bytes_to_hex(rec.frame.data),
    unique_number,
    manufacturer_code,
    device_function,
    device_class,
    industry_group,
    system_instance,
    arbitrary_address_capable: capable,
  })
}

///|
fn Replay::on_iso_request(
  self : Replay,
  idx : Int32,
  rec : LogRecord,
  fields : Array[(String, @codec.FieldValue)],
) -> Unit {
  let target = match find_field(fields, "PGN requested") {
    Some(v) => raw_u64(v).to_int()
    None => -1
  }
  let dest = match rec.id.destination() {
    Some(d) => d
    None => -1
  }
  let directed = dest >= 0 && dest != 255
  let eligible = directed && target == 126996
  let reason = if !directed {
    "broadcast request excluded from directed correlation"
  } else if target != 126996 {
    "target PGN is not Product Information (126996)"
  } else {
    ""
  }
  self.requests.push({
    line: rec.line,
    at_us: rec.at_us,
    interface: rec.interface,
    requester: rec.id.source(),
    responder: dest,
    target_pgn: target,
    directed,
    eligible,
    order: idx,
    status: if eligible {
      "pending"
    } else {
      "not_eligible"
    },
    reason,
    reply_lines: [],
    product_line: None,
    control: -1,
    control_name: None,
    suspicious_lines: [],
    window_end_us: window_end(rec.at_us, self.config.request_window_ms),
  })
}

///|
fn Replay::on_iso_ack(
  self : Replay,
  rec : LogRecord,
  fields : Array[(String, @codec.FieldValue)],
) -> Unit {
  let dest = match rec.id.destination() {
    Some(d) => d
    None => -1
  }
  if dest < 0 {
    return
  }
  let control = match find_field(fields, "Control") {
    Some(@codec.Lookup(raw, _)) =>
      if raw <= 3UL {
        Some(raw.to_int())
      } else {
        None
      }
    _ => None
  }
  match control {
    None => ()
    Some(ctrl) => {
      let target = match find_field(fields, "PGN") {
        Some(v) => raw_u64(v).to_int()
        None => -1
      }
      self.acks.push({
        line: rec.line,
        at_us: rec.at_us,
        interface: rec.interface,
        sender: rec.id.source(),
        destination: dest,
        control: ctrl,
        target_pgn: target,
      })
    }
  }
}

///|
fn control_name(control : Int32) -> String {
  match control {
    0 => "ACK"
    1 => "NAK"
    2 => "Access Denied"
    3 => "Address Busy"
    _ => "Unknown"
  }
}

///|
// The displayed endpoint is saturated if the full window cannot be
// represented. Decisions use elapsed time, including at Int64::max_value.
fn window_end(start : Int64, ms : Int64) -> Int64 {
  if ms <= 0L {
    return start
  }
  if ms > (9223372036854775807L - start) / 1000L {
    return 9223372036854775807L
  }
  start + ms * 1000L
}

///|
fn Replay::evaluate_requests(self : Replay) -> Unit {
  let window = self.config.request_window_ms
  // Records are ordered by time, then physical line. Count competing
  // requests before deciding whether any one reply is unique.
  let products : Array[Array[ProductEvent]] = []
  let acks : Array[Array[AckEvent]] = []
  let uses : Map[Int32, Int32] = Map([])
  let mut first_product = 0
  let mut first_ack = 0
  for req in self.requests {
    let ps = []
    let replies = []
    products.push(ps)
    acks.push(replies)
    if !req.eligible {
      continue
    }
    while first_product < self.products.length() &&
          self.products[first_product].msg_index <= req.order {
      first_product += 1
    }
    for j in first_product..<self.products.length() {
      let p = self.products[j]
      if (p.completed_us - req.at_us) / 1000L >= window {
        break
      }
      if p.interface != req.interface || p.source != req.responder {
        continue
      }
      if p.first_us < req.at_us ||
        (p.first_us == req.at_us && p.lines[0] <= req.line) {
        for ln in p.lines {
          req.suspicious_lines.push(ln)
        }
        continue
      }
      ps.push(p)
      uses.set(p.completion_line, uses.get(p.completion_line).unwrap_or(0) + 1)
    }
    req.suspicious_lines.sort_by(fn(a, b) { a - b })
    while first_ack < self.acks.length() &&
          self.acks[first_ack].line <= req.line {
      first_ack += 1
    }
    for j in first_ack..<self.acks.length() {
      let ack = self.acks[j]
      if (ack.at_us - req.at_us) / 1000L >= window {
        break
      }
      if ack.interface == req.interface &&
        ack.sender == req.responder &&
        ack.destination == req.requester &&
        ack.target_pgn == req.target_pgn {
        replies.push(ack)
        uses.set(ack.line, uses.get(ack.line).unwrap_or(0) + 1)
      }
    }
  }
  for i, req in self.requests {
    if !req.eligible {
      continue
    }
    let ps = products[i]
    let replies = acks[i]
    let full = (self.end_us - req.at_us) / 1000L >= window
    let lines = []
    let mut shared = false
    let mut conflict = false
    let mut control = 0
    for p in ps {
      if uses.get(p.completion_line).unwrap_or(0) > 1 {
        shared = true
      }
      for ln in p.lines {
        lines.push(ln)
      }
    }
    for ack in replies {
      lines.push(ack.line)
      if uses.get(ack.line).unwrap_or(0) > 1 {
        shared = true
      }
      // A bare ACK only confirms receipt. Distinct negative reasons conflict.
      if ack.control > 0 {
        if control != 0 && control != ack.control {
          conflict = true
        }
        control = ack.control
      }
    }
    for ln in finalize_lines(lines) {
      req.reply_lines.push(ln)
    }
    if replies.length() > 0 && !conflict {
      req.control = control
      req.control_name = Some(control_name(req.control))
    }
    if conflict || (ps.length() > 0 && req.control > 0) {
      req.status = "ambiguous"
      req.reason = "conflicting acknowledgements or product information"
    } else if shared {
      req.status = "ambiguous"
      req.reason = "same reply is a candidate for multiple requests"
    } else if ps.length() > 1 {
      req.status = "ambiguous"
      req.reason = "multiple product information replies in window"
    } else if ps.length() == 1 {
      req.status = "matched"
      req.reason = "time-associated broadcast product information within window"
      req.product_line = Some(ps[0].completion_line)
    } else if req.control > 0 {
      req.status = "negative_ack"
      req.reason = "directed acknowledgement: " + control_name(req.control)
    } else if !full {
      req.status = "observation_insufficient"
      req.reason = "log ended before the request window closed"
      if req.control == 0 {
        req.reason = req.reason + "; only ACK observed"
      }
    } else if req.control == 0 {
      req.status = "ack_only"
      req.reason = "only ACK (control 0) observed; ACK is not a product reply"
    } else {
      req.status = "no_reply"
      req.reason = "no matching product information or acknowledgement in window"
    }
    if req.suspicious_lines.length() > 0 {
      req.reason = req.reason + "; excluded product with a pre-request fragment"
    }
  }
}

///|
/// Finish replay: evaluate requests, report incomplete sessions at EOF
/// (without advancing time), sort device rows and return the result.
/// Terminal and idempotent: calling `finish` again returns the same result
/// without appending duplicate EOF diagnostics.
pub fn Replay::finish(self : Replay) -> ReplayResult {
  match self.finished {
    Some(r) => return r
    None => ()
  }
  // EOF snapshot: pending sessions are reported as incomplete, not timed
  // out. The log ending does not move the clock.
  let names : Array[String] = []
  for name, _ in self.reassemblers {
    names.push(name)
  }
  names.sort_by(fn(a, b) { if a < b { -1 } else if a > b { 1 } else { 0 } })
  for name in names {
    let re = match self.reassemblers.get(name) {
      Some(r) => r
      None => continue
    }
    let pending = re.pending_sessions()
    for p in pending {
      let state = session_state_message(
        p.expected_frames,
        p.received_frames,
        p.missing_frames,
      )
      let d = diag_basic(
        0,
        self.last_seen_us,
        name,
        "IncompleteAtEof",
        "incomplete Fast Packet session at end of log (no timeout applied): " +
        state,
      )
      self.diagnostics.push({
        ..d,
        pgn: p.pgn,
        destination: p.destination,
        lines: self.evidence({
          interface: name,
          pgn: p.pgn,
          source: p.source,
          destination: p.destination.unwrap_or(-1),
          sequence_id: p.sequence_id,
        }),
        source: p.source,
        sequence_id: p.sequence_id,
        expected_frames: p.expected_frames,
        received_frames: p.received_frames,
        missing_frames: p.missing_frames,
      })
    }
  }
  self.evaluate_requests()
  // Device identity conflicts: changes at the same (interface, source) are
  // preserved as separate observations and flagged, never merged silently.
  for d in self.devices {
    let mut conflict = false
    if d.address_claims.length() > 1 {
      let first = d.address_claims[0].payload_hex
      for i in 1..<d.address_claims.length() {
        if d.address_claims[i].payload_hex != first {
          conflict = true
        }
      }
    }
    if d.product_infos.length() > 1 {
      let first = d.product_infos[0].model_id +
        "\u{0000}" +
        d.product_infos[0].serial_code
      for i in 1..<d.product_infos.length() {
        let cur = d.product_infos[i].model_id +
          "\u{0000}" +
          d.product_infos[i].serial_code
        if cur != first {
          conflict = true
        }
      }
    }
    d.identity_conflict = conflict
  }
  self.devices.sort_by(fn(a, b) {
    if a.interface != b.interface {
      if a.interface < b.interface {
        return -1
      } else {
        return 1
      }
    }
    a.source - b.source
  })
  let result : ReplayResult = {
    messages: self.messages,
    devices: self.devices,
    requests: self.requests,
    diagnostics: self.diagnostics,
    line_count: self.line_count,
    valid_records: self.valid_records,
    error_records: self.error_records,
    end_time_us: self.end_us,
    has_format_error: self.has_format_error,
    has_protocol_error: self.has_protocol_error,
  }
  self.finished = Some(result)
  result
}
