# D36 · Budgeted enumeration of maximal cliques

[Example](../../examples/maximal_cliques.mojo) · [Native contracts](../../tests/test_maximal_cliques.mojo)

`maximal_cliques(g, visit, max_states=...)` borrows a
[SimpleUndirectedGraph](core_numbers.md). Report each nonempty
inclusion-maximal clique exactly once on a complete search.
Isolates give singleton cliques. The empty graph completes with no
reports. During each call the nonraising visitor borrows a List
of distinct vertex IDs in search order. Copy the contents to keep
them. The order is deterministic for fixed input and implementation.
No state or borrow escapes except what the caller copies.

The state budget is mandatory and nonnegative. One state is one
entered search node, including the root on nonempty input and
reported leaves. The returned CliqueSearchResult gives the number
of entered states, reports delivered and a CliqueSearchStatus.

* `complete` means every qualifying clique was visited.
* `cancelled` follows a False return, even on the last report.
  That report counts. No further callbacks run.
* `exhausted` means another state was needed to finish. A zero
  budget on a nonempty graph has this outcome without any calls.

Only a complete traversal certifies the full set. A state budget
limits search nodes. It does not bound visitor work or elapsed time.

## Search invariant

Use the adjacency representation from [D33](core_numbers.md) and
the explicit depth-first stack idea of CLRS fourth edition §20.3.
At each Bron–Kerbosch state the path R is a clique. P and X
partition the vertices outside R adjacent to all of R. P is
available to extend R and X is excluded by earlier sibling
choices. A leaf qualifies exactly when both are empty. In
particular, a vertex in X can still enlarge the clique.

The first level follows Eppstein, Löffler and Strash (ISAAC 2010).
Remove minimum-degree vertices one at a time as in the
[smallest-last order](smallest_last.md). Each vertex has at most d
neighbors that are removed later, for degeneracy d. Take each vertex
in removal order as the first of its cliques, with its later
neighbors as P and its earlier ones as X. Every clique has exactly
one first vertex. If some vertex of X neighbors all of P, no clique
here can be maximal. Skip that first vertex without a state.

Choose a pivot u in P or X maximizing its number of neighbors
in P. A maximal extension avoiding X must contain a vertex of P
outside the pivot's neighborhood. Otherwise the pivot could be
added to that extension. This also covers a pivot in the
extension because it is outside its own neighborhood. Partition
P in place and branch on just this suffix. After choosing v,
intersect both sets with its neighbors for the child. Move v
to X in the parent to prevent any later sibling from repeating
that extension. The first chosen suffix member of any eligible
maximal extension therefore leads to its only report.

## Cost and limits

Distinct states have distinct path sets. At a sibling split the
earlier chosen member cannot occur below the later sibling.
Descendants strictly increase the path size. Thus the number of
entered states S is at most min(max_states, 2^V). The unbounded
search can be exponential. Even reporting the maximal cliques
of p independent triples joined across triples takes 3^p calls.

For each first vertex, list the neighbors in P of every vertex in
P and X. Each such edge is found from its earlier endpoint, so all
lists take O(E(d+1)) time in total. A child state moves the
neighbors still in its P to the front of each list. The prefix
length is the count needed to choose the pivot. Leaving the state
restores the lengths. For maximum degree D a state costs
O((d+1)(D+1)), so S states take O(1+V+E(d+1)+S(d+1)(D+1)) time plus
visitor work. A complete search takes O(1+V+E+dV3^(d/3)), by the
analysis of the cited paper. On sparse graphs this is close to
linear, where one root holding all vertices costs O(V) per state.
The stack has at most d+1 frames with O(D) integers each. Peak
auxiliary storage is O(1+V+E+(d+1)D), excluding caller copies. The
zero and one state shortcuts use O(1). Check the state limit before
each increment, so reports ≤ states ≤ Int.max. The algorithm never
computes the exponential upper bound. A caller must still provision
memory for copies it keeps.

## Review

The tests use List and pinned sorting to compare reports against
all subsets on every simple graph through six vertices. Sorting
retains duplicate evidence. Exhaust every callback cut and state
limit on a graph with 81 maximal cliques. Check a 128-clique,
8,192 isolates and a budget of ten on 20 joined triples. The
review traced sibling exclusions and the lifetime of copies
retained past callbacks and checked the root and last report.
Larger random graphs with hubs compare against a search without
pivots. There is
no matching pinned stdlib enumerator. See [measurements](horizon.md#d36), taken
before the degeneracy order was added.
