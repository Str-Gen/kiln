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
