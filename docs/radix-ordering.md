# Stable radix ordering

Use [byte_string_order](../examples/byte_string_order.mojo) to index variable
length keys, [float_sort](../examples/float_sort.mojo) to rearrange records by
a Float32 or Float64 key and [partial_sort_copy](single-pass-selection.md) to
keep just a sorted prefix of a stream. The full sorts use stable digit
distribution as in CLRS, *Introduction to Algorithms*, fourth edition,
Sections 8.2 and 8.3. See also the [32-bit integer](integer-sort.md)
and [signed 64-bit](ordering.md) interfaces.

## Byte string indices

`byte_string_order[width](keys)` returns an owned `List[Int]` containing
the original indices in ascending unsigned lexicographic order. A strict
prefix precedes any longer key. Equal keys appear in input order.
Examples include the empty key, an embedded zero and a final 255 byte.
A zero-length table gives an empty order. The table may be a read-only
span of `List[UInt8]` records, a span of `String` values or an implementation
of `ByteStringKeys`. Strings use their exact UTF-8 bytes. No Unicode
normalization or locale rules are applied.

The table remains unchanged throughout. The result retains no reference
to it. Use [apply_permutation or a reusable plan](sequence-rearrangement.md)
to reorder one or more matching columns, including move-only records.
Applying an order to a different-length span fails before mutation.

A `ByteStringKeys` implementation supplies `__len__`, `byte_count(i)`
and `load[w](i, offset)`. Require nonnegative representable counts,
constant-time length queries and O(w) or faster access to w consecutive
bytes. Keep counts and bytes fixed throughout ordering. Accesses use
a valid key and a complete interval within that key. Implement the
scalar form w = 1 and the requested comparison width. A suffix table
can compute each length and position in a shared buffer, as in the
[tests](../tests/test_byte_string_order.mojo). This avoids allocating a
separate string for each suffix.

### Why the byte order is stable

The [iterative MSD sorter](../src/datastructures/byte_string_order.mojo)
starts with the identity order. A frame holds a contiguous group whose
keys agree before a common depth. Scan against one key, shortening the
candidate shared prefix until every record agrees. Use SIMD comparisons
at widths 8, 16, 32 or 64 and scalar handling at width one and for the
tail. The default uses the target byte width. Each full comparison
uses one mismatch bit per byte. The least significant set bit gives the
first differing position. No load crosses a key's end.

Digit zero means the key is exhausted. A real byte b has digit b+1.
Count 257 buckets, saving each digit in a UInt16 so scattering does
not fetch the key again. Exclusive prefixes give disjoint intervals
covering the frame. Scattering from left to right preserves encounter
order. Skip the terminal bucket and singletons. The remaining children
start at the next byte. Small frames of at most 16 records use stable
insertion into the sorted prefix, moving only strictly later keys.

Each distribution either finishes equal keys or creates at least two
nonempty buckets because all common bytes have been skipped. Thus
there are O(n) frames, including empty-suffix groups. Each inspected
common byte can be charged to the key compared with the pivot. A first
mismatch or endpoint adds O(1) per visited record per distribution
for fixed width. Small groups inspect each record against a bounded
number of others. For total byte length B and the fixed alphabet,
the worst-case bound is O(1 + n + B). The result owns n indices.
The explicit stack, n scratch indices, n digits and 257 counters use
O(n + 257) extra space independent of maximum key length. The
top-level insertion case allocates only the returned indices.

## Floating-point records

Use `float_sort(Span(values))` or
`float_sort[width=4](Span(rows), projection)` with a Float32 or Float64
key. The [sorter](../src/datastructures/float_sort.mojo) borrows the
mutable span and reorders it in place. No borrow escapes. Positions can
change. At n < 2 it does nothing, including zero projection calls.
Otherwise it calls a nonraising projection once per record in input
order before moving anything. The default width is the target SIMD
width for the key type. The supported widths are 1, 2, 4, 8 and 16.

| Keys | Stable ascending policy |
|---|---|
| Negative infinity | Before finite values |
| Finite values | Numerical order |
| Negative and positive zero | One tie group, preserving input signs and order |
| Positive infinity | After all finite values |
| NaNs of any sign and payload | One final tie group, preserving the original bits |

On the IEEE representation, nonnegative finite numbers increase
with their unsigned encoding. Negative encodings decrease with
numeric value. Flip the sign bit for nonnegatives and complement
every bit for negatives. Detect zeros and NaNs using the magnitude
bits, mapping both zeros to the positive-zero key and every NaN to
the largest unsigned key. Infinity stays below that final key. SIMD
applies these operations to full groups, followed by scalar cleanup.
Only the sort keys are canonicalized. The algorithm moves the
original records without changing any payload bits.

Check adjacent normalized keys for descending pairs and OR together
the XORs of adjacent keys. A byte is constant exactly when its byte
in this mask is zero. Already sorted keys need no index allocation or
record moves. Up to 16 records use stable insertion on indices.
Larger inputs use stable byte passes, least significant first,
skipping constant bytes. After each pass all processed digits are
in order because equal current digits preserve their earlier order.
[Shared radix helpers](../src/datastructures/_radix.mojo) rotate the
final gather cycles by swaps. They also serve `SignedRadixScratch`.
Each nontrivial cycle of length c needs c−1 swaps and marks its
indices fixed for the outer scan.

For p = 4 or 8 bytes the worst-case work is O(1 + p(n + 256))
plus projection and element move costs. Scratch consists of n
normalized keys, at most two n-index buffers, 256 counters and
an additional n raw keys for a caller projection. Tests compare
[exact record order and bit patterns](../tests/test_float_sort.mojo)
against an independent numeric comparator using stdlib stable sort.

The [reference panels](references.md#ordering-and-index-panels)
and [wave review](f-series/review-wave05.md) distinguish the common
Boost domains, the stability extension and host measurements.
