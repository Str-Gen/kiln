# Searching sorted spans

The three operations borrow an immutable span and a query. Lists and
arrays convert to spans. All positions are relative to the supplied
span. No borrow escapes. No input is changed. The offsets describe that
ordering only and may become stale after mutation.

* `lower_bound(values, q)` is the first position whose value does not
  precede q, or n at the end.
* `upper_bound(values, q)` is the first position whose value follows q,
  or n at the end.
* `equal_range(values, q)` returns both positions as a pair (lo, hi).
  The equivalent elements occupy [lo, hi). For an absent key both
  offsets are the same insertion position.

On an empty span n = 0, so both boundaries are zero. The order defaults
to `<`. Supply a non-raising `less(a, b)` returning Bool for a different
strict weak order, for instance `lambda a, b: a > b` on descending data.
Equivalence means neither key precedes the other. The input must already
be sorted under this order. A consistent captured comparator may record
probe counts. Unsorted data or a changing order gives unspecified results.

Use `equal_range(events, t, key=lambda e: e.timestamp)` to project each
probe to the same type as t. The payload need not have an ordering or
equality. Only a probed element is projected, and there is no projection
of the query. The algorithm borrows elements and the query. Constant
time, allocation-free comparisons and projections give the bounds below.
Account for any extra work or storage inside user callbacks separately.

## Correctness and cost

Use CLRS, *Introduction to Algorithms*, fourth edition, §2.3 exercise
2.3-6 for binary search. Strict weak ordering makes each of `x < q`
and `not (q < x)` true on a prefix. Search for the first false position.
Maintain that indices in [0, lo) satisfy the predicate and [hi, n) do
not. Initially both intervals are empty. With lo < hi the midpoint
lo + (hi−lo)//2 lies inside the remaining interval, with no overflow.
A true probe extends the prefix through that position. A false one extends
the suffix back to it. When lo == hi the unique partition is found.

Each iteration reduces the unresolved length to at most half, rounded
down. It takes at most floor(log₂ n)+1 comparisons for n > 0 and none
for n = 0. Distinguishing n+1 possible positions with binary decisions
requires at least ceil(log₂(n+1)) comparisons in the worst case, which
matches that bound. Both boundaries together also take O(log(n+1))
comparisons and O(1) scratch. The empty call costs O(1) time.

For `equal_range` the lower search first rules out everything before lo.
A missing or strictly greater candidate gives (lo, lo). A match at lo
followed by a greater value or the end gives (lo, lo+1). For a longer
run, test the final element. If it also belongs to this run the upper
bound is n. Otherwise the final index is a known false position.

Probe distances 2, 4, 8, … from lo, stopping before that known false
position. Each success proves the upper predicate true through the
probe. On failure it is false from that point onward, so binary search
only the unproved interval between the previous and current probes.
The step increment is at most the distance to the known false endpoint,
so even doubling cannot overflow.

For a matching run of length k > 0 the second phase takes O(log(k+1))
comparisons. For k ≥ 2 put j = ceil(log₂ k). Allow at most three
initial checks for the candidate, neighbor and last element. Doubling
brackets the boundary in at most j probes. The last confirmed run
position is at distance at least 2ʲ⁻¹ when a final search is needed,
and its exclusive search end is at distance at most 2ʲ. Thus fewer
than 2ʲ⁻¹ unknown positions require at most j−1 more comparisons.
This remains logarithmic worst case. A singleton
needs at most two comparisons after the lower search, while very long
runs can incur more comparisons than a second full binary search.
Every probe uses at most one projection and one comparison. In the
projection overload the callback returns a value. Use a cheap scalar
or borrowed view if constructing a projected key would be expensive.
The unprojected comparator overload accepts move-only keys.

## Integration and checks

`FlatSet` and `FlatMap` still use their specialized stored-key predicates
with the shared span loop. Their methods return owned optional snapshots,
as [before](flat-containers.md). Use the free functions on `values_view()`
or `entries_view()` for positions. Run `pixi run --locked test-bounds`,
`pixi run --locked test-flat-containers`, `pixi run --locked example-bounds`
and `pixi run --locked example-flat-containers`.

The pinned `Span.binary_search_by` accepts a signed comparator and
returns an optional matching position. Tests check membership and that
any reported index lies inside the range. Independent linear counts give
both exact boundaries. Coverage includes every sorted sequence over
{−2, 0, 2} through length eight in both directions, sliced guards, owned
payloads, captured order, comparison counts on doubled lengths and run
lengths just below, at and above powers of two.
See [Boost.Range](references.md#boostrange-sorted-bounds) and
[measurements](algorithm-benchmarks.md#sorted-bounds). Each probe
determines the next address. The algorithm stays scalar and serial.
