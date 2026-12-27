# Binary records and identifiers

See the [public example](../examples/records.mojo) and run
`pixi run --offline --locked test-records` and
`pixi run --offline --locked example-records`.

## C15 · Transactional record cursor

`RecordCursor()` is a position, initially zero. A starting offset may
be supplied if nonnegative. Reading, copying and moving this position
cost O(1). The cursor retains no reference to a buffer. Use the same
base throughout a record. Retrying with a longer span at that base is
safe after truncation. Offsets and all lengths count bytes.

* `read[dtype, order](bytes)` uses [checked integer fields](endian.md)
  including [128-bit words](integer-128.md), 24-bit values in 32-bit
  scalars and 40-, 48- or 56-bit values in 64-bit scalars. Loads are independent scalars. Only
  successful reads advance the cursor.
* `read_many[dtype, order, width](bytes, count)` decodes count fields
  into an owned list with the [batch format](endian.md#consecutive-integer-fields).
  Specify `bits=` for packed fields. Zero fields fit at the end.
  Reject negative counts, incomplete input or unrepresentable output
  size with `out_of_bounds` before updating the cursor. Use O(count+1)
  time, O(width) temporary values and O(count) output space.
* `read_payload[order, bits=32](bytes)` consumes an unsigned 16-, 24-,
  32-, 40-, 48-, 56- or 64-bit length and a complete payload. It returns an immutable
  view with the input lifetime. A zero length advances by just the
  prefix. Neither kind of read allocates. Each costs O(1) even for a
  long payload. Use List.extend on the view for an owned copy.
* `read_record[T](decode)` invokes the decoder once on a trial cursor,
  moves out its result and commits the final offset only on success.
  The transaction itself adds constant work and space. Propagate
  `EndianError` on any field or validation failure. Prefer this form
  when several operations must succeed together.
* `write_record(bytes, encode)` calls the encoder with a bounded
  `RecordWriter`. Append fields with `write` and `write_payload`
  using the same parameters as the reads. The writer copies payload
  bytes into private staging. It tracks staged size with `len` and
  checks remaining capacity before each append. Empty records fit at
  the end. On success copy the staged bytes into the destination and
  advance. Destination storage stays fixed, and all bytes outside the
  record are preserved. No callback or source borrow is retained.
* `writer.write_many[dtype, order, width](values)` stages the fields
  of an immutable span in order. Specify the same optional `bits=` as
  on a read. Empty is a no-op. Check room and every value before
  growing the staging area. A rejected append leaves all earlier
  bytes intact. For k fields this uses O(k+1) amortized time,
  O(k+b+1) on growth after b bytes, and O(width) temporary values
  beyond the staging allocation.

Negative or past-end offsets and unavailable bytes raise
`EndianError.out_of_bounds` before any range check. Unrepresentable
packed integers and payload sizes exceeding their wire width raise
`out_of_range`. A decoder or encoder may reject a field with
`partial_field`. Do not replace the supplied trial cursor or writer.
Caller side effects inside callbacks, including mutations of unrelated
buffers, are outside the transaction.

The invariant is that the public offset and destination are unchanged
while any fallible operation remains. For reads, a successful prefix
load proves that its end is representable. Compare the unsigned count
with remaining space **before** narrowing or adding. For writes,
subtract already staged bytes and prefix width from the limit. The
fixed-width store to a local field and subsequent List append cannot
partially publish a record. Recheck size once before `Span.copy_from`.
The source is a distinct, fully initialized List. Copy and offset update
have no failure path under normal allocation. As for CLRS fourth
edition §16.4 dynamic tables, the growing scratch list costs amortized
O(1) per byte, worst-case O(b+1) for an append that moves b preceding
bytes. One complete b-byte transaction uses O(b+1) time and space
beyond callback-specific work. In addition to growth, b staged bytes
are written and b copied to the destination on success. A rejected
write makes zero destination writes.

### Record verification

The pinned stdlib supplies byte order, byte swap, List and bounded
Span operations. Its file readers have different storage and rollback
semantics. The [native tests](../tests/test_records.mojo) check an
independent 26-byte mixed-width fixture at nine offsets and all 27
extent choices. Compare guards, all bytes, moved results, position and
retry. Exercise all eight prefix width/order combinations on lengths
0, 1, 255, 256, 65,535 and 65,536. Inject UInt64.max lengths,
Int.max offsets, late range errors and a rejection after staging a
whole second record. Compare reversed loads with pinned byte swap.
The [Boost procedure](references.md#c15--record-fields) checks the
wire layout. Transaction control is supplied by the comparison driver.

### Record measurements

Use [the CPU and build protocol](horizon.md#verification-method).
The [driver](../benchmarks/records.mojo) times fixed 19-byte framing
plus n = 0, 3, 31, 255, 4,099 or 65,539 payload bytes. Store three
batches of ⌊131072/(19+n)⌋ records clamped to [2,2048] and a single
input payload. Construct fixtures outside timing, validate by shifts,
and time reads, writes or rejection at the last byte separately.
Timed reads touch fields and at most one payload byte. Publication
includes staging, copy and release. A rejected write discards its
scratch. All 18 paired workload checksums agreed. Median ns (MAD)
of seven samples after two warmups.

| Path | n | Intel Mojo | Intel Boost adapter | AMD Mojo | AMD Boost adapter |
|---|---:|---:|---:|---:|---:|
| Read | 0 | 10.8 (0.011) | 1.26 (0.002) | 4.47 (0.005) | 1.31 (0) |
| Write | 0 | 162 (2.4) | 38.5 (0.067) | 58.1 (0.034) | 40.9 (0.068) |
| Write | 65,539 | 3,699 (91) | 3,682 (25) | 1,512 (14) | 1,948 (26) |
| Reject | 65,539 | 1,546 (8.5) | 1,812 (14) | 611 (10) | 792 (0) |

The adapter is faster for tiny records. Its fixed schema combines
bounds checks. Scratch growth and copying dominate large writes.
The Intel large-write medians are close relative to the spread.

## C16 · Canonical UUIDs

[`UUID`](../src/datastructures/uuid.mojo) owns an inline
`Array[UInt8,16]` in text order. Construct it from exactly 16 bytes
or 36 ASCII bytes in 8-4-4-4-12 hex groups. Case is insignificant on
input. Check length before reporting the first incorrect byte. No
normalization of bits, alignment requirement or host-order conversion.
Equality includes all bits. `to_bytes()` returns a copy. `version()`
is the raw high nibble of byte 6, including unassigned values. Byte 8
prefixes 0, 10, 110 and 111 partition the variant space into NCS,
RFC, Microsoft and reserved. No generator or validity policy for a
specific version is implied.

After i bytes, the text cursor has advanced by 2i plus one for each
group boundary already crossed. Each digit maps bijectively to its
lowercase hex nibble after folding ASCII case. Encoding and decoding
therefore invert each other on the 128-bit domain. Four hyphens and
32 hex digits fit the local output array exactly. The writer receives
only ASCII. All operations take constant time and space for this fixed
width, excluding the destination writer's own growth.

The native tests use pinned `hex`, `atol` in base 16 and String case
conversion. They check every individual bit, all 16 × 256 metadata
combinations, both extremes, independent copies, every text truncation,
nine invalid characters at each of 36 positions and invalid binary
lengths. The [external check](references.md#c16--uuid) covers the common
text grammar and known-version classification. No matching pinned
stdlib UUID codec was found.

### UUID measurements

The [driver](../benchmarks/records.mojo) verifies complete text and
bytes before timing. Use the same warmups, samples and build as for
records. Fixtures retain n inline UUID values, n string descriptors
and 36n text bytes plus allocator overhead. Parsing includes a 16-byte
value copy. Formatting includes writing and releasing a new string.
All eight [paired workloads](references.md#c16--uuid) agreed in
checksum. Times are median ns per UUID (MAD).

| Path | n | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|---:|
| Parse | 1 | 26.9 (0.02) | 26.8 (0.074) | 30.3 (0.18) | 18.8 (0.052) |
| Parse | 4,099 | 111 (0.12) | 130 (1.2) | 104 (0.81) | 101 (0.19) |
| Format | 1 | 37.2 (0.78) | 6.14 (0.008) | 38.7 (0.056) | 8.31 (0.005) |
| Format | 4,099 | 36.6 (0.29) | 6.12 (0.012) | 38.6 (0.042) | 8.38 (0.005) |

The parse ordering depends on batch and CPU. Boost formatting wins
throughout this sweep. Keep the scalar contract and flag formatting
as a potential future optimization for UUID-heavy producers.
