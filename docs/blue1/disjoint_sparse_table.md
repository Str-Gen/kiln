# D68 · Disjoint sparse table

[Example](../../examples/disjoint_sparse_table.mojo) · [Native contracts](../../tests/test_disjoint_sparse_table.mojo)

`DisjointSparseTable[M](values)` borrows a List or immutable
Span and owns an independent snapshot. Use the existing
[Monoid](../iterative-segment-tree.md) laws and value-copy
requirements. The combine operation is associative with a
two-sided identity. It can depend on order and can change a
value when combined with itself. This extends the [overlapping
table](../range-queries.md) to a broader class of operations.

Read the fixed size with `len(table)`. The only data query,
`query(start,end)`, returns the ordered aggregate of
[start,end). Reject bounds outside 0 ≤ start ≤ end ≤ n.
Return a new identity on empty intervals, including [0,0)
on empty input. Each answer is independently owned. Copies
of the table remain valid when the input or original table
is moved, edited or destroyed.

## Construction and proof

At level k partition into aligned blocks with two halves of
length 2ᵏ, truncating only at the end of the data. Sweep
backward over each left half to form suffixes, prepending
the earlier item. Sweep forward over each right half to
form prefixes, appending the later item. Row zero needs
only a compact input copy. Each fold maintains the original
order. Endpoints are formed by adding at most the remaining
length, including a final partial left half. Check aggregate
slot bytes before allocation and handle zero-size values
without division by zero.

For distinct first and last positions i < j, take the highest
set bit k of i XOR j using the pinned scalar bit_width. They
agree above k and differ there. The interval therefore starts
in the left half and ends in the right half of **one** block.
Its two stored aggregates meet at the midpoint without gaps
or overlap. One ordered combine suffices. Empty and singleton
intervals bypass the bit scan. This divide-and-conquer layout
uses the same binary partitions as merge sort (CLRS fourth
edition §2.3).

For n > 0 there are L = max(1,ceil(log₂ n)) rows of n
aggregates. An empty table has no rows. Build, storage and
copy cost O(1+n log(n+1)) aggregate operations or slots.
Length and queries cost O(1), with at most one combine and
O(1) temporary aggregate slots. Sufficient memory is required.
For variable-size results count their actual storage and
costs separately. In particular concatenating single-character
Strings can store Θ(n²) bytes and a query may copy Θ(n) bytes.

## Review

Compare every tagged String interval at sizes 0–69 with
left-to-right concatenation. Exercise independent slices,
source destruction, excess input capacity, zero-size elements,
empty/singleton results and invalid bounds. Use the seed
6801 stream modulo 201 minus 100 for all intervals on 16
sizes through 257, comparing sums and minima with direct
folds, SegmentTree and SparseTable as appropriate. Cross
power-of-two boundaries at length 65,537. No pinned stdlib
disjoint table was identified. See [measurements](horizon.md#d68).
