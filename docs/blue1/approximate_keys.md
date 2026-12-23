# D83 · Bounded edit-distance lookup

[Example](../../examples/approximate_keys.mojo) · [Native contracts](../../tests/test_approximate_keys.mojo)

`approximate_keys(map,query,k)` borrows a D81 RadixMap and a
List or immutable Span of arbitrary bytes. Return an
`ApproximateLookup` whose `matches` are detached
`ApproximateKey` records in unsigned lexicographic key order.
Each contains the full `key` and exact `distance` at most k.
The distance is Levenshtein with unit insertions, deletions and
substitutions. A transposition costs two edits. No value is
copied. Neither input changes.

Allow the empty map, empty stored key and empty query. The
distance from empty is the other length. Zero requests exact
equality. Reject negative bounds and unrepresentable temporary
or output storage. `visited_bytes` counts consumed edge bytes,
including the byte triggering a cutoff. `pruned_subtrees`
counts branches cut before reaching a viable child.

## Recurrence and pruning proof

Use the dynamic programming principle from CLRS fourth edition
chapter 14. For depth d and query prefix length j, D(d,j)
measures the cost of transforming the path into the first j
query bytes. At depth zero the costs equal j. Column zero
costs d. Otherwise minimize the preceding row's j entry plus
one, the current row's preceding entry plus one and the
preceding row's preceding entry plus the byte mismatch. These
are precisely the possibilities for the last edit or match.

A cost at most k requires |d−j| ≤ k, even if all common bytes
match. Keep just these columns and cap larger costs at k+1.
Outside entries cannot contribute to a later cost ≤ k through
a nonnegative increment. With k = Int.max all relevant columns
fit and saturated addition suffices. Guard band width, depth
plus k, column end and array byte sizes. The query must be
shorter than Int.max so the exclusive end is representable.
Allocation must succeed.

Any successful alignment to a descendant crosses this row at
some column with cumulative cost ≤ k. Thus a minimum greater
than k excludes the whole subtree, even partway along a
compressed edge. Checking only the current full-query distance
would incorrectly prune, for example, an exact prefix of a
longer query. Report terminal keys using the full-query column
only. D81 sibling order and visiting a terminal before its
extensions preserve unsigned key order.

## Bounds and checks

Let B be the number of edge bytes actually examined, W =
min(query length + 1, 2k + 1), H the maximum visited path
height in nodes and Z the number of returned keys plus their
total byte length. Traverse iteratively, saving a row per
active branching or terminal ancestor and swapping two row
buffers along each label. Time O((B+1)W + Z), scratch
O((H+1)W), detached output O(1+Z). Worst case B includes all
label bytes. No speedup is assumed at loose thresholds. The
pinned List provides owned rows and keys. No stdlib edit
distance index was identified.

Six native cases include all 127 binary keys through length six
as both dictionary and queries at nine bounds, then 512 seeded
compressed-key mutations (8301). Compare every candidate with
a separate full rectangular edit table. Also test threshold
zero, Int.max, empty keys, invalid bounds, transposition, a
65,537-byte narrow band, pruning before a long edge ends, all
256 next bytes and 2,048 nested prefix levels. Check detached
outputs after clearing and count strong owners of payloads.
