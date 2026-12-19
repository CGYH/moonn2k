# Third-party sources

This file records external sources used for protocol definitions, lookup
tables, reference vectors, or implementation cross-checks, with the pinned
version 0.2.0. No upstream source code was copied into
the pure core; layouts, lookup names and sentinels are data re-expressed in
MoonBit.

## canboat (field layouts, lookups, sentinels)

- Upstream: <https://github.com/canboat/canboat>
- File used: `docs/canboat.json`
- Pinned revision: `canboat/canboat@6ce848c6048ae81414c90dd3cee57699f98c6738`
  (SchemaVersion 2.8.0)
- SHA-256 of the fetched file:
  `3f5dc2c725ebcd7bb953ace431f9a7c057481762d72a509e27e91d3008d6d2bb`
- License: Apache-2.0 (as stated by the upstream project)
- What was used:
  - per-PGN field names, bit offsets, bit lengths, units, resolutions,
    signedness and field types for the 20 supported PGNs (59392, 59904, 60928,
    126464, 126992, 126993, 126996, 127245, 127250, 127251, 127257, 127258,
    128259, 128267, 129025, 129026, 129033, 129283, 129539, 130306);
  - per-field `UnknownValue`, `OutOfRangeValue` and `ReservedValue` sentinels;
  - lookup tables: `DIRECTION_REFERENCE`, `DIRECTION_RUDDER`,
    `WIND_REFERENCE`, `ISO_CONTROL`, `PGN_LIST_FUNCTION`, `SYSTEM_TIME`,
    `CONTROLLER_STATE`, `EQUIPMENT_STATUS`, `MAGNETIC_VARIATION`,
    `WATER_REFERENCE`, `RESIDUAL_MODE`, `YES_NO`/`YES_NO_1BIT`, `GNSS_MODE`,
    `CERTIFICATION_LEVEL`, `DEVICE_CLASS`, `MANUFACTURER_CODE`,
    `INDUSTRY_CODE`.
- Modifications: none to the upstream data file. The MoonBit representation
  renames helper functions and re-expresses tables as MoonBit arrays in
  `src/pgn/lookups.mbt`. This is a data-derived independent implementation,
  not a translation of CANboat's `analyzer` or `common` source code.
- The pinned `canboat.json` carries `UnknownValue` / `OutOfRangeValue` /
  `ReservedValue` per field; 0.2.0 uses them directly. An earlier document
  revision had incorrectly claimed upstream had no per-field sentinels.

## NMEA public report and standard pages

- NMEA 2000 standards page: <https://www.nmea.org/nmea-2000.html>
  (target standard generation: NMEA 2000 Version 3.000 with amendments).
- PGN Web Report 3.002 (86-page PDF; SHA-256
  `246310fcb8a0041a924233ae112c5ced05e8c0c232c88872fa809cb032b1b100`),
  used for message meanings, field order and explicit limits (e.g. 59904
  length 3 without padding, page 1; 126464 PGN list, page 6; 126996 page 12;
  127257 page 15; 129025 page 35). The report is not redistributed in this
  repository.

## Project-chosen policies (not standard constants)

- Fast Packet inactivity timeout default 1000 ms and the ISO request
  correlation window 2000 ms (left-closed, right-open).
- Final-frame 0xFF padding in Fast Packet frames; receivers derive valid bytes
  from the declared length.
- Session cap 32, staged-frame cap 32, tombstone capacity 16.
- Strict exact-length policy for fixed layouts, including rejecting shorter
  upstream `MinLength` variants (e.g. 126996 132 bytes, 127258 6 bytes).
- PGN 126464 accepts Fast Packet reassembled payload lengths 1..223 bytes;
  other Fast Packet PGNs stay 9..223 bytes.

## Fast Packet padding

The 0xFF padding of short final frames is an engineering choice aligned with
common implementations. Receivers derive valid payload bytes from the declared
length, so padding never leaks into decoded values.

## moonbitlang/core

- Resolved by the installed toolchain (release `0.1.20261126`, moonc
  v1.0.0-rc1, recorded in `.moonbit-version`); the compiler floor
  `.moonc-minimum` is asserted by CI.
- The native `cmd/n2k` file adapter uses `moonbitlang/core/async/fs` to read
  `replay` log files; the pure core does not import file or OS packages.
- License: Apache-2.0.
