# D72 · Offline distinct counts

[Example](../../examples/offline_distinct.mojo) · [Native contracts](../../tests/test_offline_distinct.mojo)

`offline_distinct(values, requests)` borrows a List of ordered
keys and a List of (start,end) pairs. Return an owned
`DistinctCounts`. For each original request, `counts` records
the number of distinct keys in [start,end). Require a consistent
strict weak order under <. Keys equivalent in this order count
once. This excludes unhandled NaNs. Neither hashing nor copying
input elements is required. No references escape.

Check all bounds before ordering or scanning. Reject any request
outside 0 ≤ start ≤ end ≤ n. Empty requests give zero without
moving an endpoint. Empty batches return an empty List. An empty
input permits only [0,0). Repeats preserve all answer positions.
The result also reports `insertions` and `removals` as unsigned
128-bit counts of positions entering and leaving the active
window. Start at [0,0), visit only nonempty windows, and stop at
the last one. No final cleanup moves enter the totals.

## Ordering and proof

Sort positional IDs by key with pinned stable sort (fixed
insertion runs followed by bottom-up merging). In that order
a strict increase starts a new class. Equivalent positions
are contiguous by the ordering law. Assign each original
position its dense class ID. The working frequencies count
exactly the positions in [l,r) for each class. Crossing zero
changes the distinct count by one. All other frequency changes
leave it alone.

Sort the indices of nonempty requests by floor(start/B), with
B = ⌊√n⌋ computed by division and binary search when n > 0.
Within an even block order by increasing end and within an
odd block by decreasing end. Break ties by smaller start,
preserving duplicate order. This is Mo's algorithm. For each
[a,b), expand to encompass both windows, then shrink to the
new endpoints. Thus even a move between disjoint windows never
removes an absent position. Store the count at the original
request index. The endpoint differences give exact add and
remove counts because each endpoint moves monotonically
within a step. Each tally is at most 2nq and fits 128 bits
on the target platforms. Validate Int buffer byte bounds up
front. Sufficient memory is still required.

## Worst-case bounds

Let n be the number of values and q the number of requests.
Sorting costs O(n log(n+1)+q log(q+1)) time for bounded-cost
comparisons. The left endpoint travels O(n+qB) positions
since its block never decreases. The right endpoint travels
O(n) per occupied block, including the jump into that block.
There are at most ⌈n/B⌉ blocks. Each move and each answer
cost O(1). Total time is O(1+n log(n+1)+q log(q+1)+(n+q)√n).
Space is O(1+n+q) including the sort buffers. For an empty
batch or one with only empty windows, cost is O(1+q) time
and space. Copying the result costs O(1+q).

## Review

Compare every window of 3,280 ternary arrays of length 0
through 7 against pinned Set. Check the exact itinerary of a
four-block batch including duplicates, disjoint moves and an
empty request. Reverse request order and check both totals.
Alternate long, short and empty requests 4,097 times on a
constant input and verify only 4,097 insertions and no
removals. Check 1,024 seeded windows (7201) on each of
nine sizes with duplicate and all-distinct data, move-only
keys with order equivalence different from equality, Strings,
integer extremes, invalid requests and copy isolation.
No matching pinned stdlib batch solver identified. See
[measurements](horizon.md#d72).
