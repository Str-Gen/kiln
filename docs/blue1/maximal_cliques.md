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

Pivot selection scans each row at most once plus the pivot row
twice for marking. Intersections scan at most V entries and the
chosen row twice. Total scalar time is O(1+S(V+E+1)) plus visitor
work. One shared Bool marker and one path occupy O(V+1) space.
The stack retains up to min(V,S) frames with O(V) integers
each. Peak auxiliary storage is O(1+V min(V,S)), excluding
caller copies. The zero and one state shortcuts use O(1). The
graph bounds cover doubled Int list capacity. Before allocating,
check frame capacity in bytes. Check the state limit before each
increment, so reports ≤ states ≤ Int.max. The algorithm never
computes the exponential upper bound. A caller must still provision
memory for the selected budget.

## Review

The tests use List and pinned sorting to compare reports against
all subsets on every simple graph through six vertices. Sorting
retains duplicate evidence. Exhaust every callback cut and state
limit on a graph with 81 maximal cliques. Check a 128-clique,
8,192 isolates and a budget of ten on 20 joined triples. The
review traced sibling exclusions and the lifetime of copies
retained past callbacks, checked the root and last report, and
included a full frame for the last permitted state. There is
no matching pinned stdlib enumerator. See [measurements](horizon.md#d36).
