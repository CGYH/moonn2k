# PGN support matrix (20 PGNs)

All layouts are pinned to `canboat/canboat@6ce848c6048ae81414c90dd3cee57699f98c6738`
(`docs/canboat.json`, SchemaVersion 2.8.0). Field names, offsets, lengths,
signedness, resolutions, units, lookup tables and the per-field
`UnknownValue` / `OutOfRangeValue` / `ReservedValue` sentinels are reproduced
from that file; see `THIRD_PARTY.md`, `fixtures/pgn20-vectors.json` and the
legacy `fixtures/pgn-vectors.json` for 0.1.2 reference payloads.

Bit offsets are LSB-first from the start of the payload. A fixed layout
accepts **exactly** the length shown; shorter or longer payloads raise
`InvalidPayloadLength(pgn, expected, actual)` before field decoding.
PGN 126464 is the only variable-length layout (`1 + 3n`, `0 <= n <= 74`,
1..223 bytes after Fast Packet reassembly); malformed lengths raise
`InvalidPgnList`.

| PGN | Name | Transport | Length | Fields (name offset/bits) | Declared sentinels (raw values) |
|---:|---|---|---:|---|---|
| 59392 | ISO Acknowledgement | single | 8 | Control 0/8, Group Function 8/8, Reserved 16/24, PGN 40/24 | Control lookup U=255 OOR=254 RSV=253; Group Function U=255 OOR=254 RSV=253 |
| 59904 | ISO Request | single | 3 | PGN requested 0/24 | — |
| 60928 | ISO Address Claim | single | 8 | Unique Number 0/21, Manufacturer Code 21/11, Device Instance Lower 32/3, Device Instance Upper 35/5, Device Function 40/8, Spare 48/1, Device Class 49/7, System Instance 56/4, Industry Group 60/3, Arbitrary address capable 63/1 | Unique Number U=2097151 OOR=2097150 RSV=2097149; Manufacturer Code U=2047 OOR=2046 RSV=2045; Device Function U=255 OOR=254 RSV=253; Device Class U=127 OOR=126; System Instance U=15 OOR=14; Industry Group U=7 |
| 126464 | PGN List (Transmit and Receive) | Fast Packet | 1+3n | Function Code 0/8, PGN list 8/24 each (n entries) | Function Code U=255 OOR=254 RSV=253 |
| 126992 | System Time | single | 8 | SID 0/8, Source 8/4, Reserved 12/4, Date 16/16 (d), Time 32/32 (0.0001 s) | SID U=255 OOR=254 RSV=253; Source U=15 OOR=14; Date U=65535 OOR=65534 RSV=65533; Time U=4294967295 OOR=4294967294 RSV=4294967293 |
| 126993 | Heartbeat | single | 8 | Data transmit offset 0/16 (0.001 s), Sequence Counter 16/8, Controller 1 State 24/2, Controller 2 State 26/2, Equipment Status 28/2, Reserved 30/34 | Data offset U=65535 OOR=65534 RSV=65533; Sequence U=255 OOR=254 RSV=253; states U=3 |
| 126996 | Product Information | Fast Packet | 134 | NMEA 2000 Version 0/16 (0.001), Product Code 16/16, Model ID 32/256 text, Software Version Code 288/256 text, Model Version 544/256 text, Model Serial Code 800/256 text, Certification Level 1056/8, Load Equivalency 1064/8 | 16-bit Version & Product Code: U=65535 OOR=65534 RSV=65533; 8-bit Certification Level & Load Equivalency: U=255 OOR=254 RSV=253 |
| 127245 | Rudder | single | 8 | Instance 0/8, Direction Order 8/3, Reserved 11/5, Angle Order 16/16 signed (0.0001 rad), Position 32/16 signed (0.0001 rad), Reserved 48/16 | Instance U=255 OOR=254 RSV=253; Direction Order U=7; Angle Order/Position U=32767 OOR=32766 RSV=32765 |
| 127250 | Vessel Heading | single | 8 | SID 0/8, Heading 8/16 (0.0001 rad), Deviation 24/16 signed (0.0001 rad), Variation 40/16 signed (0.0001 rad), Reference 56/2 lookup, Reserved 58/6 | SID U=255 OOR=254 RSV=253; Heading U=65535 OOR=65534 RSV=65533; Deviation/Variation U=32767 OOR=32766 RSV=32765; Reference U=3 |
| 127251 | Rate of Turn | single | 8 | SID 0/8, Rate 8/32 signed (3.125e-8 rad/s), Reserved 40/24 | SID U=255 OOR=254 RSV=253; Rate U=2147483647 OOR=2147483646 RSV=2147483645 |
| 127257 | Attitude | single | 8 | SID 0/8, Yaw 8/16, Pitch 24/16, Roll 40/16 (all signed, 0.0001 rad), Reserved 56/8 | SID U=255 OOR=254 RSV=253; Yaw/Pitch/Roll U=32767 OOR=32766 RSV=32765 |
| 127258 | Magnetic Variation | single | 8 | SID 0/8, Source 8/4 lookup, Reserved 12/4, Age of service 16/16 (d), Variation 32/16 signed (0.0001 rad), Reserved 48/16 | SID U=255 OOR=254 RSV=253; Source U=15 OOR=14; Age U=65535 OOR=65534 RSV=65533; Variation U=32767 OOR=32766 RSV=32765 |
| 128259 | Speed | single | 8 | SID 0/8, Speed Water Referenced 8/16 (0.01 m/s), Speed Ground Referenced 24/16 (0.01 m/s), Speed Water Referenced Type 40/8 lookup, Speed Direction 48/4, Reserved 52/12 | SID U=255 OOR=254 RSV=253; both speeds U=65535 OOR=65534 RSV=65533; type U=255 OOR=254 RSV=253; direction U=15 OOR=14 |
| 128267 | Water Depth | single | 8 | SID 0/8, Depth 8/32 (0.01 m), Offset 40/16 signed (0.001 m), Range 56/8 (10 m) | SID U=255 OOR=254 RSV=253; Depth U=4294967295 OOR=4294967294 RSV=4294967293; Offset U=32767 OOR=32766 RSV=32765; Range U=255 OOR=254 RSV=253 |
| 129025 | Position, Rapid Update | single | 8 | Latitude 0/32 signed (1e-7 deg), Longitude 32/32 signed (1e-7 deg) | both U=2147483647 OOR=2147483646 RSV=2147483645 |
| 129026 | COG & SOG, Rapid Update | single | 8 | SID 0/8, COG Reference 8/2 lookup, Reserved 10/6, COG 16/16 (0.0001 rad), SOG 32/16 (0.01 m/s), Reserved 48/16 | SID U=255 OOR=254 RSV=253; COG Reference U=3; COG/SOG U=65535 OOR=65534 RSV=65533 |
| 129033 | Time & Date | single | 8 | Date 0/16 (d), Time 16/32 (0.0001 s), Local Offset 48/16 signed (60 s per raw count) | Date U=65535 OOR=65534 RSV=65533; Time U=4294967295 OOR=4294967294 RSV=4294967293; Local Offset U=32767 OOR=32766 RSV=32765 |
| 129283 | Cross Track Error | single | 8 | SID 0/8, XTE mode 8/4 lookup, Reserved 12/2, Navigation Terminated 14/2 lookup, XTE 16/32 signed (0.01 m), Reserved 48/16 | SID U=255 OOR=254 RSV=253; XTE mode U=15 OOR=14; Navigation Terminated U=3; XTE U=2147483647 OOR=2147483646 RSV=2147483645 |
| 129539 | GNSS DOPs | single | 8 | SID 0/8, Desired Mode 8/3 lookup, Actual Mode 11/3 lookup, Reserved 14/2, HDOP 16/16 signed (0.01), VDOP 32/16 signed (0.01), TDOP 48/16 signed (0.01) | SID U=255 OOR=254 RSV=253; modes U=7; HDOP/VDOP/TDOP U=32767 OOR=32766 RSV=32765 |
| 130306 | Wind Data | single | 8 | SID 0/8, Wind Speed 8/16 (0.01 m/s), Wind Angle 24/16 (0.0001 rad), Reference 40/3 lookup, Reserved 43/21 | SID U=255 OOR=254 RSV=253; speed/angle U=65535 OOR=65534 RSV=65533; Reference U=7 |

`U` = canboat `UnknownValue` (maps to `NotAvailable`); `OOR` =
`OutOfRangeValue` (maps to `OutOfRangeValue(raw)`); `RSV` = `ReservedValue`
(maps to `ReservedValue(raw)`). A lookup raw value that is not in the table
and is not one of the declared sentinels stays `Lookup(raw, None)`. Valid
zero is always a real value, never a sentinel. A field with no declared
sentinel has no implicit all-ones NA rule.

Lookup tables (upstream English names):

- `DIRECTION_REFERENCE`: 0 True, 1 Magnetic, 2 Error (U=3).
- `DIRECTION_RUDDER`: 0 No Order, 1 Move to starboard, 2 Move to port (U=7).
- `WIND_REFERENCE`: 0 True (ground referenced to North), 1 Magnetic (ground
  referenced to Magnetic North), 2 Apparent, 3 True (boat referenced),
  4 True (water referenced) (U=7).
- `ISO_CONTROL`: 0 ACK, 1 NAK, 2 Access Denied, 3 Address Busy.
- `PGN_LIST_FUNCTION`: 0 Transmit PGN list, 1 Receive PGN list.
- `SYSTEM_TIME`: 0 GPS, 1 GLONASS, 2 Radio Station, 3 Local Cesium clock,
  4 Local Rubidium clock, 5 Local Crystal clock.
- `CONTROLLER_STATE`: 0 Error Active, 1 Error Passive, 2 Bus Off.
- `EQUIPMENT_STATUS`: 0 Operational, 1 Fault.
- `MAGNETIC_VARIATION`: 0 Manual, 1 Automatic Chart, 2 Automatic Table,
  3 Automatic Calculation, 4 WMM 2000, 5 WMM 2005, 6 WMM 2010, 7 WMM 2015,
  8 WMM 2020, 9 WMM 2025.
- `WATER_REFERENCE`: 0 Paddle wheel, 1 Pitot tube, 2 Doppler,
  3 Correlation (ultra sound), 4 Electro Magnetic.
- `RESIDUAL_MODE`: 0 Autonomous, 1 Differential enhanced, 2 Estimated,
  3 Simulator, 4 Manual.
- `GNSS_MODE`: 0 1D, 1 2D, 2 3D, 3 Auto.
- `CERTIFICATION_LEVEL`: 0 Level A, 1 Level B.
- `DEVICE_CLASS` and `MANUFACTURER_CODE`: full upstream value tables are in
  `src/pgn/lookups.mbt`.
- `YES_NO` / `YES_NO_1BIT`: 0 No, 1 Yes.

Key edge cases exercised by tests:

- 127250 and 129026 Reference raw 3 is the declared UnknownValue, so it
  decodes to NotAvailable, never "Simulator".
- 130306 Reference 3 and 4 mean boat-referenced and water-referenced true
  wind; they are not historical apparent-wind synonyms.
- 127257 Pitch 0x7FFF is NotAvailable; Yaw and Roll retain their values.
- 129033 Local Offset has a 60 s resolution; raw -60 = -3600 s.
- 129539 HDOP/VDOP/TDOP are signed 16-bit fields per the pinned layout.
- 127251 Rate raw 1 is kept as raw 1 and displays 0.00000003125 rad/s.

## Test coverage map

Each PGN is covered by `src/pgn/pgn_test.mbt` (0.1.2 baseline) and
`src/pgn/pgn20_test.mbt` (new PGNs and list layout): normal reference
payload, boundaries, declared sentinels, wrong length rejection, encode/decode
round-trip, independent fixed-byte decode and independent field encode.

| PGN | Primary tests |
|---:|---|
| 59392 | `PGN-59392 ISO Acknowledgement`; CLI `CLI 59392 and 126464 decode output`; replay negative/ack tests |
| 59904 | `PGN-59904 ISO Request`; replay request-correlation tests |
| 60928 | `PGN-60928 ISO Address Claim`; `replay device summary` |
| 126464 | `PGN-126464 list layout`, `PGN-126464 encode`, `PGN-126464 short Fast Packet routes`, `replay conflict and session restart` |
| 126992 | `PGN-126992 System Time` |
| 126993 | `PGN-126993 Heartbeat` |
| 126996 | `PGN-126996 Product Information`, `PGN-126996 fast packet end-to-end`, replay demo/missing tests |
| 127245 | `PGN-127245 Rudder` |
| 127250 | `PGN-127250 Vessel Heading`, `PGN-127250 and 129026 reference 3 is unknown` |
| 127251 | `PGN-127251 Rate of Turn`; CLI precision test |
| 127257 | `PGN-127257 Attitude` |
| 127258 | `PGN-127258 Magnetic Variation` |
| 128259 | `PGN-128259 Speed` |
| 128267 | `PGN-128267 Water Depth` |
| 129025 | `PGN-129025 Position Rapid`; CLI precision test |
| 129026 | `PGN-129026 COG SOG Rapid`, reference-3 test |
| 129033 | `PGN-129033 Time & Date` |
| 129283 | `PGN-129283 Cross Track Error` |
| 129539 | `PGN-129539 GNSS DOPs` |
| 130306 | `PGN-130306 Wind Data`, `PGN-130306 Wind reference codes 3 and 4` |

## Transport notes

- Classic CAN frames are 0..8 data bytes. Single-frame PGNs decode only the
  exact layout length; direct `decode`/`decode-frame` take the transport kind
  from the registry metadata, not from payload length.
- Fast Packet PGNs (126464 and 126996) use the first frame's 6 payload bytes
  and later frames' 7 payload bytes, at most 32 frames / 223 bytes.
- PGN 126464 is deliberately allowed as a Fast Packet PGN with reassembled
  payload lengths 1..8 bytes (1, 4, 7 are legal list lengths); every other
  Fast Packet PGN still requires 9..223 bytes after reassembly.
- A known PGN whose payload bytes are `1..8` long is never auto-promoted from
  a classic single frame to Fast Packet because of its length.

Fast Packet timeout default (1000 ms), request window default (2000 ms),
0xFF final-frame padding and the 32-session / 32-staged-frame / 16-tombstone
caps are project choices, not NMEA standard constants.
