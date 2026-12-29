# Compressed real vectors

Use [SparseVector](../src/datastructures/sparse_vector.mojo) with the
[public example](../examples/sparse_vector.mojo). Operations use binary64
with gradual underflow, round to nearest with ties to even, and
`--fp-mode contract=off`. Checked errors use `MatrixError`. Allocation
assumes available memory. All operands are borrowed for the call and
left intact on success and failure. Each result owns its storage.

## E233 · Assembly

Construct `SparseVector(n)` for all zeros, or pass a span of
`SparseVectorEntry(index, value)` pairs as the second argument. Accept
0 ≤ n ≤ Int.max. Reject a negative size, then check every index in
[0,n) and each finite weight in input order, including zeros. Sum all
weights for each index exactly, round once and omit both signs of zero.
A nonfinite rounded sum raises an arithmetic failure. In particular,
a large intermediate cancellation can still yield a subnormal.

`len(x)` is the logical dimension. The two contiguous arrays returned
by `indices()` and `values()` each have length `nnz()`. The former is
strictly increasing and the latter contains only finite nonzeros.
All four queries cost O(1). The views are read-only and borrow the
owner until it moves, is replaced or is destroyed. Copying costs
O(1+z) time and storage for z nonzeros, moving costs O(1). Lookup
`x[i]` checks the same bounds even on empty input, returning +0 for
missing entries. Binary search costs O(log(2+z)) worst-case time and
O(1) space. There is no public mutation.

The initial pass checks monotonicity. Ordered input takes O(1+m)
work for m pairs. Otherwise sort a copy with the pinned stable merge
sort, O(1+m log(m+1)) worst-case time and O(m) scratch. As in CLRS
fourth edition §2.3, the merge levels each process at most m elements.
Adjacent runs now partition the input by index. After each run the
two output prefixes represent exactly the finished coordinates. The
[CSR duplicate rule](sparse-matrix.md#canonicalization) uses a fixed
exact accumulator for runs longer than two. Output growth is geometric,
so total copying is O(z) and peak list storage O(1+z), independent of n.
Ordered input needs only constant additional scratch.

The pinned stdlib supplies List, Span, Dict, sort and scalar math.
Its collections lack an equivalent compressed vector. The
[native tests](../tests/test_sparse_vector.mojo) compare small dyadic
sums with a Dict and sorted keys and compare representation and lookup
with one-row CSR. Exact cancellation, ownership, extreme dimensions
and invalid inputs are checked separately.

## E234 · Scaled addition

`x.scaled_add(y, alpha=1, beta=1)` returns a new vector with entries
αxᵢ + βyᵢ. Require equal sizes and finite scales even for empty
supports. A zero coefficient skips that support. Aliasing, including
`x.scaled_add(x, 1, -1)`, is valid. Omit rounded zeros. Reject
nonfinite rounded results and more than `Int.max // 16` stored
entries. The [example](../examples/sparse_scaled_add.mojo) drops a
coordinate after exact cancellation.

The same merge handles a CSR row and a vector. The smaller unconsumed
index is the next coordinate of the union. Equal heads consume both.
Int.max is a safe end marker even for the largest dimension. Only
matching heads require a two-product sum. The [CSR scaled pair](sparse-matrix.md#c51--scaled-addition)
uses an exact FMA shortcut or exact bins and one final rounding.
Intermediate overflow or underflow need not lose a representable sum.
The cursors advance at most p+q positions for active support lengths p
and q. Total work is O(1+p+q), including geometric growth of the two
lists. Space is O(1+z) including growth for z surviving entries. There
is no dense scratch, and the result can outlive both inputs.

## E235 · Inner product

`x.dot(y)` requires equal logical sizes and returns a binary64 scalar.
It visits only common indices, in ascending order. Empty or disjoint
supports give +0. The default `exact=True` sums exact products into
the [fixed bins](quadrature.md#exact-summation-and-rounding), then
rounds once. This can recover a finite result even after cancellation
of individually overflowing terms. A negative result that underflows
to zero retains its sign. Exact cancellation gives +0.

For the evaluation order of an unfused scalar loop use
`x.dot[exact=False](y)`. Each product rounds before addition to the
running sum, initially +0. Any nonfinite rounded product, intermediate
sum or final result raises an arithmetic failure. Once infinite or
NaN, an ordered sum of binary64 terms cannot become finite again.
The [example](../examples/sparse_dot.mojo) illustrates the difference.

Both modes take a compile-time lane count (1 by default, also 2, 4
or 8). The intersection skips the smaller head because no later index
can match it. Equal heads consume one pair, or an entire block if
both lists have enough remaining entries and all index lanes match.
Logical indices can have gaps. Only storage positions need to be
consecutive. The block loads need scalar alignment. The ordered mode
multiplies lanes together and adds products in position order, without
a horizontal reduction. Exact mode decomposes each pair independently.
For fixed width, at most p+q cursor advances and bounded work per
step give O(1+p+q) worst-case time for p and q stored entries.
The accumulator and lane scratch need O(1) space and no heap allocation.

## E236 · Outer product

`x.outer(y, max_bytes=Int.max)` returns [CSRMatrix](sparse-matrix.md)
of shape (len(x), len(y)). Empty supports yield all zeros and the
offset array still contains one boundary per row plus a final boundary.
Each nonzero pair gives one binary64 multiplication. Omit signed zeros,
including products rounded to zero. Overflow raises an arithmetic
failure. The inputs may alias and the matrix retains no views.

For r rows and supports of lengths p and q, require the upper bound
8(r+1)+16pq bytes to fit in the requested nonnegative budget.
Check offsets, then divide the remaining allowance by the pair size
and p (when nonzero) before multiplying. A storage error occurs
before any allocation, even if some products would underflow.
This budget covers the three list payloads on the 64-bit target.
It excludes descriptors, allocator overhead and inputs. The result
reserves pq entries, including capacity for any omitted zeros.

Traverse the p rows and q columns in their respective sorted orders.
Every output position has one possible source pair. No sorting,
duplicate merge or column workspace is needed. A prefix sum of stored
row lengths gives the CSR boundaries. The work is O(1+r+pq) worst
case with O(1) scratch beyond the result. If no products underflow,
writing the three arrays already requires that much work.
See the [bounded example](../examples/sparse_outer.mojo).
