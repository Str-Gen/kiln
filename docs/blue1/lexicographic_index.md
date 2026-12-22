# D06 · Two-field ordered index

[Example](../../examples/lexicographic_index.mojo) · [Native contracts](../../tests/test_lexicographic_index.mojo)

Use `FlatMap[CompositeKey[A,B],V]` for one value per ordered pair.
`CompositeKey(first, second)` consumes the fields. Both fields must be
copyable and have stable strict weak orders. Compare first fields and
break ordering ties on the second fields. Two pairs identify the same
entry whenever neither precedes the other. The [flat map](../flat-containers.md)
retains the original key on assignment. Exact lookup takes logarithmic
comparisons. Insert and erase can shift O(n) rows. Stored keys, values
and assigned copies follow the existing map contract.

`prefix_window(map, first, lower=None, upper=None)` borrows the map
and probes. Return a read-only contiguous window in ascending second
field order with first equivalent to the probe and second in
[lower, upper). Missing bounds are open-ended. A reversed interval
raises, even on an empty map. Equal bounds, absent prefixes and empty
maps yield empty spans. End the view before mutation, movement or
destruction of the map. The view borrows no probe or temporary key.

Binary search finds both partition points in O(log(n+2)) comparisons
and constant scratch. The span takes constant time to form without
copying elements. Iterating all h matches costs O(h), so total query
work is O(log(n+2)+h). The input occupies O(retained capacity+1).
Add field comparison and any caller copy costs. Construction of a
composite key moves two fields, comparison needs at most three field
comparisons and copying copies each field once.

Before either boundary all earlier first fields qualify. At equivalent
first fields the second must precede the supplied bound. With no
bound, exclude the whole group for a lower boundary and include it for
an upper boundary. These predicates each form a prefix under the map's
ordering. Binary search retains the partition point inside its closed
search interval and halves the interval on every step, as in the
CLRS 4th ed., chapter 2 search invariant. Scalar comparisons require
no arithmetic sentinels, alignment assumptions or vector width.

## Review and evidence

At 12 checkpoints in a 1,200-edit replay (seed 601), sort the live
keys of a pinned stdlib Dict using `builtin/sort.mojo` and filter
them linearly. This checks 40,608 valid windows including missing
prefixes, one-sided bounds and empty intervals. String first fields
with both Int extrema show why manufacturing a sentinel would lose
matches. Equivalent tagged first fields retain their original
representative. Locating one match among 4,096 equal first fields
uses at most 52 first-field comparisons. The [external replay](horizon.md#d06)
covers integer pair order and bounds. Origin checking ties the span
to the owning flat map.
