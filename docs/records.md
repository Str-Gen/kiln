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
  including optional 24-bit values in 32-bit scalars. Loads are
  independent scalars. Only successful reads advance the cursor.
* `read_payload[order, bits=32](bytes)` consumes an unsigned 16-, 24-,
  32- or 64-bit length and a complete payload. It returns an immutable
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

Negative or past-end offsets and unavailable bytes raise
`EndianError.out_of_bounds` before any range check. Invalid 24-bit
integers and payload sizes exceeding their wire width raise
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
