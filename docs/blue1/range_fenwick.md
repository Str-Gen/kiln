# D67 · Two Fenwick trees for range updates

[Example](../../examples/range_fenwick.mojo) · [Native contracts](../../tests/test_range_fenwick.mojo)

`RangeFenwick(count=0)` owns a line of count zeros.
`RangeFenwick(values)` snapshots a borrowed List of Int64
values. Reject negative counts, unrepresentable storage or
coefficients. The size is fixed. Copies own both trees.
All ranges are half-open with 0 ≤ start ≤ end ≤ n.
Invalid bounds raise before accessing storage.

* `add(start,end,delta)` adds a signed Int64 delta throughout
  the interval. Empty ranges are no-ops, even at Int64.min.
  Check each present endpoint change, its index product and
  each resulting Fenwick cell for Int64 representability.
  A failure leaves every cell unchanged.
* `prefix_sum(end)` and `range_sum(start,end)` return exact
  Int64 sums for [0,end) and [start,end). Narrow only the
  requested answer. Empty sums are zero. A sum outside
  Int64 raises, with no mutation.
* `len(tree)` reads n in O(1).

The representability contract applies to coefficients and
requested answers. A successful edit can leave a logical
point or a prefix outside Int64. A later cancelling difference
or edit can bring it back into range. No borrowed views escape.

## Coefficients and transaction

Let dᵢ = aᵢ−aᵢ₋₁ with a₋₁ = 0. Store dᵢ and i·dᵢ in two
parallel Fenwick arrays. As in the [point tree](../fenwick-tree.md),
cell i covers [i & (i+1), i]. Summing a prefix of length k
counts dᵢ exactly k−i times for i < k. Its sum is therefore
k times the first Fenwick prefix minus the second. Building
uses the telescoping endpoint difference for the first tree
and a temporary array of moment prefixes for the second.
Check both input coefficients and both resulting cells.
No unused input capacity is copied.

Adding x on [l,r) changes dₗ by x and, if r < n, dᵣ by
−x. Merge the two increasing ancestor paths by cell index.
On shared ancestors the difference changes cancel, but
the moment changes sum to (l−r)x. Validate a cell's final
values together so a transient intermediate overflow cannot
reject a valid edit. Replay the same paths to commit only
after successful preflight. Both passes visit each touched
cell exactly once and use no allocation.

On these targets the count limit for eight-byte cells gives
n < 2⁶⁰. The snapshot constructor also checks 16-byte scratch.
An initial difference has magnitude below 2⁶⁴, so its index
product fits signed 128 bits before testing the Int64 limit.
Each stored input product has magnitude at most 2⁶³. Partial
sums and both endpoint adjustments also fit signed 128 bits.
Each query adds at most 60 signed 64-bit cells per tree. A
prefix multiplies a sum of magnitude below 2⁶⁹ by k. Use a
signed 256-bit scalar for that product, the subtraction and
the difference of prefixes. This covers the full range even
before narrowing to Int64.

Build, storage and independent copy take O(n+1) time or
space. Each query or edit costs O(1+log(n+1)) worst-case
time and O(1) scratch since an index step sets or clears
one more binary position. Sufficient memory is required.

## Review

Compare every query and every dyadic block after editing all
windows of lengths through 12. Replay 2,048 operations per
size from 1 to 4,097 with seed 6701, checking every final
point. For 1,024 more edits with seed 6702 recompute all
affected blocks from a seven-point wide model and check
each interval or its required overflow. Check rollback on
late coefficient failures and successful merging at full
shared ancestors. An oversized prefix may still produce a
valid single-point query. There is no matching pinned
stdlib operation. See the [native replay](horizon.md#d67).
