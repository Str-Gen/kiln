# D66 · Inverse prefix sums

[Example](../../examples/frequency_fenwick.mojo) · [Native contracts](../../tests/test_frequency_fenwick.mojo)

`FrequencyFenwick(count=0)` owns count zero bins.
`FrequencyFenwick(values)` snapshots a borrowed List of
nonnegative Int64 frequencies with an exact total at most
Int64.max. Reject invalid counts, negative values and
unrepresentable totals. Counts and indices use Int. Empty
tables are valid. Copies are independent.

* `len(table)` and `total()` return size and total in O(1).
* `prefix_sum(end)` counts occurrences in [0,end), including
  zero for end = 0. Require 0 ≤ end ≤ n.
* `get(i)`, `set(i,value)` and `add(i,delta)` require
  0 ≤ i < n. Signed Int64 deltas may decrease a bin. Check
  bin nonnegativity and total range before changing state.
* `select(k)` takes a zero-based Int64 occurrence rank.
  Return i with prefix(i) ≤ k < prefix(i+1), or n if absent.
  Negative k raises. This matches the missing-result policy
  of [bit selection](bit_select.md).

All queries return independent scalars. No borrowed views
escape. Invalid operations raise without changing any bin.

## Invariants and review

Use the [signed Fenwick tree](../fenwick-tree.md) with
a stronger invariant. Every dyadic cell and every prefix
is a sum of nonnegative terms bounded by the total, so the
wrapping arithmetic of the general implementation is exact
here. Reject an update before writing if delta < −old or
delta > Int64.max−total. Neither test negates a potentially
minimum signed delta. Replacement subtracts two nonnegative
Int64 values. The difference is always representable. Once
the two bounds hold, every touched block lies between zero
and the new total.

Binary lifting searches for the longest prefix with count
at most k. Start with end = 0 and the largest power of two
at most n. Before testing a step, end is divisible by twice
the step. The Fenwick cell ending at end+step therefore
covers exactly the proposed extension. Accept if it fits
the remaining count, including extensions of zero mass
where the bins have frequency zero. Nonnegativity makes
every larger extension infeasible after rejection. Halving
until unit steps fixes every bit of the endpoint. For a
present rank the next bin must contain the occurrence.
Storage checks limit n to Int.max divided by eight on both
targets, covering end+step and all internal index operations.

Construction, storage and independent copy cost O(n+1).
Point edits, reads, prefix sums and selection take worst-case
O(1+log(n+1)) time and O(1) scratch. Construction requires
available memory. Review also tightened the general count
constructor to reject unrepresentable element byte sizes
before allocation.

Compare every rank and cumulative total with Lists on all
9,841 frequency tables over 0, 1, 2 through length eight.
Use 1,024 edits at each of ten sizes from 1 through 257,
including rollback checks every fifth operation. Continue
the seed 6601 stream, choosing index by high half modulo n
and value by state modulo seven. Exercise long zero runs,
empty and missing ranks, late invalid input, Int64 extrema,
copy and input destruction. Pinned stdlib has no direct
equivalent. See the [native replay](horizon.md#d66).
