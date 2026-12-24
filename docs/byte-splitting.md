# Splitting and decoding byte fields

Use [split_bytes](../examples/byte_split.mojo) to index a buffer, or
[decode_escaped_fields](../examples/escaped_list.mojo) to remove quoting
and escapes and keep decoded values after discarding the input.
All positions count bytes. NUL and non-UTF-8 values are ordinary data.
All four functions borrow an immutable byte span for the call. Select a
compile-time width of 1 (the default), 8, 16, 32 or 64.

## Delimiter ranges

`split_bytes[width, compress](data, delimiter)` accepts one UInt8 delimiter.
`split_bytes_if[width, compress, P](data)` uses a [BytePredicate](ascii-trim.md)
with a pure, constant-cost, lane-independent test. The default matches
ASCII whitespace. Both produce a `List[ByteRange]`. Each half-open
`[start, stop)` satisfies `0 <= start <= stop <= len(data)`. Construct
ranges manually only with these bounds. Equality compares both offsets
and `len` is their difference. Copy, comparison, length and display have
bounded cost for machine integers.

For `,a,,b,` the default result indexes the five fields `""`, `a`, `""`,
`b` and `""`. With `compress=True`, adjacent delimiters count once, even
when several distinct bytes satisfy the predicate. Both edge empties
survive. An empty buffer yields one empty field in either mode.
The offsets survive a move or release of the original storage. Use
them on the same byte contents to recover the original fields.

The [implementation](../src/datastructures/byte_split.mojo) tracks the
byte after the previous delimiter. Each full, byte-aligned SIMD load
classifies one block. Mask bit zero describes the earliest byte. Clearing
the lowest set bit enumerates delimiters in order. With compression,
`bits & ~(bits << 1)` and `bits & ~(bits >> 1)` mark run starts and ends.
Their set bits pair in order. A run starting at the previous block's
trailing delimiter boundary extends that run. It advances the next
field start without emitting another empty field. The scalar tail uses
the same boundary rule. At end emit the final range unconditionally.
For n bytes and f fields, work is O(n + f), with O(f) output and O(1)
scratch at fixed width. This uses the geometric table growth analysis
in CLRS, fourth edition, chapter 16.

## Escaped lists

Both decoders use `[width, strict_quotes=False]` and the arguments
`(data, delimiter=44, quote=34, escape=92)`. The defaults are comma,
double quote and backslash. Use three distinct bytes.

- Each unescaped quote toggles quoted state anywhere in a field.
  Quotes disappear. A delimiter in quoted state is literal.
- Escape followed by lowercase `n` emits LF, even when `n` is a marker.
  Otherwise escape followed by any marker emits that byte.
- Empty input gives **zero** fields. Nonempty inputs keep consecutive
  and edge empties. Two quotes alone produce one empty field.
- An unmatched opening quote consumes the remaining bytes by default.
  Enable strict quotes to reject it. Doubled quotes toggle twice, so
  `"a""b"` decodes to `ab`. Use the [record readers](record-formats.md)
  for CSV with doubled-quote escaping.

`EscapedListError` reports `invalid_dialect` before parsing, or the byte
offset of a `dangling_escape`, `unknown_escape` or, in strict mode, an
`unclosed_quote`. Escape errors are detected in input order. The strict
quote check occurs after all bytes. A failed parse releases the partial
result. No caller buffer changes.

| API | Owned storage | Access |
|---|---|---|
| `decode_escaped_list` | One `List[UInt8]` per field in an outer list | Move or edit fields independently. Ordinary list invalidation rules apply. |
| `decode_escaped_fields` | `EscapedFields` with one byte list and one end offset per field | `len` and indexing take O(1). A field borrows immutable bytes from the result. Negative indices and indices at or beyond the count raise `out_of_bounds(i)`. |

A default `EscapedFields()` has no fields. Copies take O(decoded bytes +
fields + 1) time and storage. Moves take O(1). A borrow must end before
its owner moves or dies. Both decoders use O(n + 1) amortized work and
O(n + 1) worst-case storage including the output. The packed form reserves
n bytes even when many markers disappear. End offsets can repeat.

The [decoder](../src/datastructures/escaped_list.mojo) uses one state
machine with two implementations of a private output trait. Scalar and
SIMD scans identify candidate markers. The serial step remembers the
opening quote and first uncommitted byte. It copies each literal run
once and skips a marker consumed by the previous escape, including
across block boundaries. Every load fits in the span. Remaining bytes
use the scalar classifier.

## Checks

Mojo 1.3.0 `StringSpan.split(",")` checks the uncompressed text cases
and nonempty rows without quoting or escaping. Its views borrow text.
The [range tests](../tests/test_byte_split.mojo) use a separate cursor for
compressed runs. The [decoder tests](../tests/test_escaped_list.mojo)
check literal fixtures, errors, all byte values, shifted marker pairs,
ownership and agreement between both layouts. See the [Boost
comparison](references.md#searching-and-splitting-panels) and [wave
review](f-series/review-wave03.md) for exact coverage and timings.
