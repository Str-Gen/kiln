# Typed binary archives

[Scalar example](../examples/archive_scalar.mojo) · [Custom record](../examples/archive_record.mojo) · [Collections](../examples/archive_sequence.mojo) · [Optional values](../examples/archive_optional.mojo) · [Review](f-series/review-wave40.md)

Kiln defines a compact, explicitly versioned wire format. Use a
matching codec at each end. Boost.Serialization uses its own archive
headers and metadata. Its binary archives require a separate reader.

## Reading and writing

Create `ArchiveWriter(limit=...)` to stage data in owned storage.
The default byte limit is `Int.max`. `writer.put[C](value)` borrows
its input for the operation. `writer.bytes()` borrows the encoded
prefix until mutation, movement or destruction. `writer^.finish()`
transfers the buffer into a list. A failing write removes all bytes
staged by that operation. Reserved capacity may change.

Pass a byte span to `ArchiveReader(data)`. `reader.get[C]()` returns
one owned value and advances the position on success. `position()`
and `remaining()` count bytes. Copies share the immutable input and
advance independently. A failed operation preserves both position
and remaining item budget. Use a subspan for an offset into a larger
packet. Check `remaining() == 0` if the entire input must be consumed.

| Codec | Bytes |
|---|---|
| `ArchiveScalar[d,order]` | Signed or unsigned 8, 16, 32 or 64 bits, or binary32 or binary64. Preserve all bits, including NaN payloads. Little endian by default. |
| `ArchiveRecord[C,tag,version]` | Four-byte type tag, two-byte version, four-byte body length, then exactly one C. Version defaults to 1. |
| `ArchiveSequence[C]` | Four-byte item count, then that many C values in order. Decodes into an owned list. |
| `ArchiveIntegers[d,order,width]` | Same bytes as a sequence of 16-, 32- or 64-bit integer fields. Default width 1. Widths 2, 4, 8 and 16 use batch operations with scalar tails. |
| `ArchiveOptional[C]` | A zero byte for absence, or one followed by C. Zero, an empty list and an absent value have different encodings. |

All metadata and counts are unsigned little endian, independent
of a scalar's byte order. Lengths exclude the ten-byte record
header. A nested reader sees only the declared payload. A type tag
and version must match exactly. Changing a schema requires explicit
selection of a new codec or migration by the application.

## Bounds and policy

`max_items` defaults to 65,536 on the reader. Every counted element
consumes one unit, including a list inside another list. Use
`items_left()` to inspect the shared remaining allowance across
successive reads. `max_payload` defaults to 67,108,864 bytes for
each framed body. Item and payload limits serve different purposes.
Choose them for the input and the size of the decoded types. They
do not bound arbitrary allocation inside user codecs.

Implement `ArchiveCodec` with a movable, destructible `Value`, a
positive lower bound `min_size` on encoded bytes, and static methods
`write` and `read`. Call `put` and `get` on the supplied objects
in matching order. Propagate `ArchiveError` and leave these objects
in place. A custom validation failure can raise `invalid_value`.
A codec succeeding below its minimum raises `invalid_codec`.
External side effects in a codec survive failure.

`ArchiveError` distinguishes invalid limits, output, payload and
item limits, size overflow, truncation, extra bytes in a record,
type and version mismatch and invalid optional tags. Before list
allocation the reader checks the remaining budget, minimum bytes
and the representability of storage. On failure it drops every
successfully decoded prefix value.

Allow O(1) overhead per field plus codec work, amortized for
growing output. For b wire bytes and n list items the built-in
codecs take O(b+n+1) time with storage for the input or output,
decoded values and a stack proportional to the codec nesting depth.
Bulk operations use the existing [record kernels](records.md).
Pointer tracking, object identity, schema discovery and implicit
version upgrades are outside this format.

## F421 · Pairs

`ArchivePair[A, B]` encodes a native two-element Tuple in
left-to-right order, with exactly the wire bytes of A then B.
Types may differ or coincide. There is no tag, padding or item
count. The minimum size is the sum of the two minima. Use the
transactional `put` and `get` above. A write borrows both fields.
A read returns owned fields, including move-only values. A
failure drops completed fields, rolls back the byte cursor or
output length and restores the item budget. Empty input is
truncated. Only counts nested in a field use the item budget.

Time is the sum of the two codec costs plus constant work and
any growable output cost. In addition to codec scratch and
returned storage, decoding can hold one pending value per field.
No references to the original input are retained by the pair.

## F422 · Heterogeneous tuples

`ArchiveTuple[C0, C1, ...]` maps a nonempty pack of codecs to
a native Tuple of their Value types. Encode in index order
without padding, count or tags. The two-field spelling has the
same representation as ArchivePair. Reject an empty schema at
compile time since every archive codec promises positive progress.
The minimum is the sum of field minima. A short input, including
an empty one, raises truncated. Use the same ownership, borrowing
and rollback rules as for pairs. The reader stages each value
in a typed slot until all fields succeed, then moves each out
once. For k fields use O(k) work plus the codec and output costs
and O(k) typed slots plus nested scratch.

## F423 · Tagged alternatives

`ArchiveVariant[A, B, ...]` maps two through 256 codecs with
distinct Value types to a pinned `std.utils.variant.Variant`
in that order. Write exactly one unsigned byte holding the
zero-based codec index followed by the selected payload. The
tag depends on schema order. Reordering types changes the wire
format. Use distinct wrapper types if two alternatives would
otherwise have the same Value.

The minimum size is one plus the smallest payload minimum.
The get preflight reports truncated on any shorter input, even
before inspecting a tag. Otherwise an unknown index raises
invalid_tag. Write borrows the active value and read returns
an owned Variant including move-only alternatives. No item
charge for the tag. Nested budgets, errors and rollback follow
the enclosing put/get. With k choices, allow O(k) dispatch
work plus the selected codec cost, and temporary space for
one alternative plus its scratch.

## F424 · Counted dictionaries

`ArchiveTable[K, V]` encodes a pinned Dict with K.Value keys and
V.Value values. Use copyable fields and hashable, equatable keys
with stable hashes and equivalence for the whole operation.
Equal keys must hash alike. The pinned Dict requires both fields
copyable for borrowed iteration. Write a four-byte little-endian
count and then one K followed by one V for each entry in Dict
iteration order. Order is unspecified. Compare decoded maps by
content. For a fixed row order or repeated keys use
`ArchiveSequence[ArchivePair[K, V]]` instead.

The empty dictionary encodes as four zeros. Empty input is
truncated. Reading charges one item per entry in addition to
nested counts. Check the count against the budget and remaining
minimum bytes before reading any keys. A repeated key raises
invalid_value before decoding its second value. No entry is
overwritten. The surrounding put/get restores the whole operation
on failure. A successful read owns its table. Writing borrows
the dictionary and retains no references.

Allow O(n) expected and O(n²) worst-case work to read n entries
under constant-cost equality and hashing. Add codec costs and
O(n) table storage plus owned payloads. Writing scans the Dict
iteration extent, potentially including deleted slots, plus
encoding and output growth. It requires only per-entry scratch
in addition to field and output storage.
