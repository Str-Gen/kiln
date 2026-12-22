# D117 · Validate a maximum matching and build a minimum cover

[Example](../../examples/bipartite_cover.mojo) · [Native contracts](../../tests/test_bipartite_cover.mojo)

[Hopcroft–Karp](../bipartite-matching.md) returns a minimum cover
together with its own maximum matching. Use bipartite_cover for
an independently supplied list of pairs. Borrow the graph and
the pairs. Use partition-local IDs in [0,m) and [0,n). Reject
oversized partitions, bad IDs, repeated matched endpoints,
missing matched edges and a nonmaximum matching. No partial
result escapes. Either partition may be empty. An empty graph
requires empty pairs and gives two empty lists. Duplicated graph
edges are allowed. The output owns sorted IDs on each side.

Validate each pair in both mate arrays, then scan graph edges
to prove membership and build unmatched adjacency. Parallel
copies of a matched pair cannot advance alternating reachability,
since the reverse step returns to the same left vertex. From
every free left vertex, traverse unmatched edges to the right,
then matched edges to the left. A free right endpoint yields an
augmenting path and rejects the certificate.

Otherwise every edge from a reached left vertex goes to a
reached right vertex, including its mate. Therefore unreached
left vertices plus reached right vertices cover every edge.
Each matched pair contributes exactly one such endpoint and
free vertices contribute none. Any cover needs at least one
endpoint per disjoint pair, so this cover and matching are
both optimal. Each row is scanned once. O(1+m+n+E) total time
and space including at most E adjacency IDs, m pending left IDs
and m+n mate slots. Each input record is borrowed and scalar.

Tests enumerate all graphs through 3 by 4 and all vertex subsets,
cross-check Hopcroft–Karp, force rejected certificates and follow
32,768 matched edges. See [cardinality comparison](horizon.md#d117).
