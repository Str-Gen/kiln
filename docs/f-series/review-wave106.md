# F421–F424 · Composite archives

[Contract](../archive.md#f421--pairs) · [Controls](../references.md#composite-archive-controls) · [Verification](verification.md)

Each codec has a positive minimum byte count. Preflight can
therefore reject impossible lengths before allocating a table.
A tuple read holds each completed value in a typed optional
slot until the last field succeeds. On failure each populated
slot drops its own value. The outer transaction restores both
the byte cursor and the remaining item count. An AMD standalone
address-sanitized probe tracked 1,024 opens and exactly 1,024
drops across 508 rollbacks and four completed reads.

The Boost.Serialization field visitor matched all 9,363 pair
images, 5,958 tuples with a Fusion visitor, 12,288 tagged choices
and 2,064 tables. These comparisons use a custom sink with the
Kiln byte order and framing. Boost binary archive compatibility
and object tracking are outside the contract. Dictionary output
follows actual iteration order. Equality after decoding is
independent of insertion order.

At `553c114` AMD checked 1,631 exports and passed 920 test
runners with 3,757 reported cases, 918 examples, ten package
and export jobs and 141 portability checks. All 322 optimized
drivers built.

## Checking the one-byte tag limit

A separate AMD package client at F431 used a move-only
`Item[i]` containing a UInt8 and a matching `Codec[i]` with a
one-byte minimum and an unsigned byte payload. Instantiate
`ArchiveVariant` with these codecs in increasing order for
i = 0…255. Concatenate two bytes per alternative, i and i XOR
173. Read each record, verify the first and last active types,
write it back and compare the entire 512-byte buffer. The reader
finished with no bytes left. A 257th distinct codec triggered
the intended arity diagnostic.

The 256-alternative build took 134.86 s and 711,584 KiB peak
RSS at `-j 1 -O3 -I build` while the host was running validation.
This is a compile-cost observation under load. Keep the large
probe separate from routine tests. Local sources and logs are
in `experiments/F423/tests/cap*.mojo` and
`profiling/blue0/dec29/423-cap*.log`.

## Archive measurements

The [composite procedure](../references.md#composite-archive-timing-procedure)
gave matching checksums for all 40 cells per CPU. Values are
Kiln / Boost medians ± MAD in µs for 16,387 values and ns for one.
Modes 0–3 write pairs, triples, alternatives and dictionaries.
Mode 4 reads the dictionary.

| Mode and size | AMD | Intel |
|---|---|---|
| 0 16387 | 69.4±0.13 / 34.7±0.065 | 61.5±0.33 / 21.4±0.018 |
| 1 16387 | 81.8±0.23 / 37.4±0.045 | 68±0.12 / 24.6±0.063 |
| 2 16387 | 35.4±0.52 / 14.7±0.015 | 27.6±0.067 / 9.97±0.033 |
| 3 16387 | 76.2±0.61 / 53±0.4 | 65.6±0.76 / 40.2±0.34 |
| 4 16387 | 304±1.1 / 228±2.2 | 397±9.6 / 301±2.5 |
| 0 1 | 31.5±0.17 / 24.4±0.32 | 65±12 / 46±0.53 |
| 4 1 | 56.6±0.27 / 11.4±0.18 | 52.7±0.53 / 9.3±0.0032 |

The C++ visitor was faster on both CPUs in the displayed cases.
The map read includes a hinted ordered insertion on sorted keys in the
control, while Kiln checks duplicates in a hash table. These
measurements include fresh output storage and destruction. On each
CPU the reduced runs used 976 and 1,127 aligned allocations
including setup. The difference covers all five modes together.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.01 | 341092 | 82081 | 15616 |
| AMD Boost | 1.06 | 293864 | 38208 | 12032 |
| Intel Mojo | 5.50 | 373484 | 82980 | 22120 |
| Intel Boost | 2.12 | 374296 | 43379 | 13788 |
