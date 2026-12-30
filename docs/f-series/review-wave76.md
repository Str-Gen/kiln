# F301–F304 · Editing URI authority fields

[Contract](../uri-fields.md) · [Boost.URL fixtures](../references.md#uri-authority-field-edits) · [Verification](verification.md)

## Field boundaries

The editor validates each field before committing a replacement.
The host checker is shared with the URI parser. A valid host literal
cannot leak an internal colon into the port. The common port scanner
uses unsigned comparisons, a mask in input order and a scalar tail.
Width one stays the default. Tests check all seven widths, all byte
values, unaligned groups, two simultaneous failures, and the offset
relative to a field, authority or complete URI.

For the user, password, host and port respectively, 5,094, 6,792,
8,490 and 4,245 pairs of complete buffers agreed with Boost.URL
before and after removal. Comparisons use valid encoded values.
Native tests independently assemble and reparse 4,096 interleaved
edits, exercise absent versus empty fields and require rollback on
raw delimiters and malformed literals. The host removal rule keeps
an existing authority and never creates one.

At `28bbbbf`, AMD passed 1,525 unique exports, 800 runners with
3,359 tests, 798 examples, ten package and export checks, 90
portability checks and 292 optimized drivers. Intel passed the
four focused pairs, build and packaged examples. See
`profiling/blue0/dec29/w76/`.

## Costs

Use the [field procedure](../references.md#uri-field-timing-procedure)
with [uri_fields.mojo](../../benchmarks/uri_fields.mojo). All 180
variants per host matched on 42 input and operation checksums.
Each entry below gives median ± MAD across 21 samples. The port
replacement rows use ns per call, including the new authority's
storage. Large digit counts are syntax stress cases. No conversion
to a network port number is performed.

| Digits | AMD scalar / 16 / 64 / Boost | Intel scalar / 16 / 64 / Boost |
|---:|---:|---:|
| 3 | 29.0±0.15 / 29.4±0.10 / 29.1±0.04 / 5.9±0.01 | 59.4±20 / 29.3±0.42 / 29.4±0.49 / 10.8±1.4 |
| 5 | 29.8±0.08 / 29.7±0.13 / 29.9±0.07 / 8.18±0.04 | 30.1±0.78 / 29.0±0.33 / 29.2±0.37 / 10.6±0.82 |
| 65 | 60.9±0.16 / 46.6±0.17 / 46.3±0.32 / 19.6±0.16 | 66.2±1.3 / 47.7±1.6 / 47.3±1.2 / 10.1±0.40 |
| 1,027 | 307±3.3 / 107±3 / 90.3±0.33 / 237±3.3 | 254±6.7 / 112±3.3 / 99.3±3.3 / 34.0±1.3 |
| 16,387 | 3380±5 / 566±5 / 396±5 / 3160±9.5 | 2920±22 / 868±8.5 / 757±45 / 400±9.5 |

A five-digit port has no full vector group at these widths.
The three-digit Intel scalar run varied substantially. Long
port replacement at width 64 reached about 41 and 22 GB/s
of supplied digits. Width 32 took 466±10 ns on AMD and
729±16 ns on Intel for 16,387 digits. Boost reused storage and
won the short replacements on both hosts and the long one on
Intel. SIMD alone does little for the other three validators.

The following operations use 16,387 bytes in each field under
test, with results in microseconds. The individual text setters
have one width-independent implementation. The full operations
report width 64.

| Operation | AMD Mojo / Boost | Intel Mojo / Boost |
|---|---:|---:|
| Parse | 76.9±0.33 / 24.6±0.05 | 66.8±0.24 / 18.3±0.03 |
| Replace user | 15.8±0.04 / 17.6±0.01 | 13.8±0.07 / 18.2±0.004 |
| Replace password | 15.8±0.03 / 18.7±0.006 | 13.6±0.06 / 18.2±0.008 |
| Replace host | 18.9±0.14 / 17.6±0.006 | 17.1±0.06 / 18.2±0.004 |
| Set all and serialize | 52.6±0.18 / 60.9±0.11 | 49.4±0.24 / 65.5±0.94 |
| Add and remove port | 1.01±0.005 / 3.21±0.03 | 1.91±0.02 / 0.451±0.02 |

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 4.40 | 381144 | 180841 | 12032 |
| AMD Boost | 1.96 | 368344 | 128309 | 12032 |
| Intel Mojo | 8.76 | 379112 | 183007 | 19532 |
| Intel Boost | 4.91 | 418164 | 142972 | 13792 |

Both reduced runs counted 420 aligned allocation requests at
one repetition and 521 at two. C++ compilation includes linking
the prepared URL archive. Raw results are under
`profiling/F304/{amd,intel}/trial1`.
