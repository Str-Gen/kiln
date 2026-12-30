# D30 · Offline undirected connectivity

[Example](../../examples/offline_connectivity.mojo) · [Native contracts](../../tests/test_offline_connectivity.mojo)

`offline_connectivity(n, events)` borrows a List of ConnectivityEvent
values. Start with n isolated vertices. Each event specifies one
ConnectivityOp and two endpoints u and v in [0,n).

* `add` inserts one copy of {u,v}.
* `remove` erases one copy. Reject a removal when no copy is live.
* `query` returns the connectivity of u and v at that time.

Order within a pair does not matter. Parallel copies leave an edge
active until the last removal. A loop obeys the same lifetime rules
and never joins components. The returned List owns one
`ConnectivityAnswer` per query, in chronological order, containing
the zero-based event position `time`, `connected`, `size_u`,
`size_v` and `component_count`. No queries give an empty List.
An empty universe allows only an empty log. Invalid endpoints,
unrepresentable layouts or unmatched removals raise without modifying
the log or exposing a partial result. Ordinary allocation failure
follows the native containers.

## Proof and review

Map each canonical endpoint pair to its current interval and positive
multiplicity using OrderedMap. Count only query positions when
recording interval endpoints. Start at the next query when the first
copy is added and end just before the next query after the last removal.
An unclosed interval ends after the final query. This gives exactly
the active query set even for many updates between queries. Validate
all removals, including loops and logs with no queries.

Halve the query range repeatedly and contract the graph on the way.
In a range of queries, an edge alive throughout can be joined for good.
Then only vertices with a query or with an edge that starts or stops
inside the range can still matter. Drop all others, adding them to the
component count. Each kept vertex remembers how many input vertices it
stands for. A range with q queries and p edge ends inside keeps O(q+p)
vertices and edges, and its two halves are built from it by a linear
search. The ranges on one level are disjoint, so a level costs
O(Q+I) for Q queries and I nonempty nonloop lifetimes. A range of one
query has no edges left and reads its answer directly. Waiting right
halves are contracted before the left half is searched. They cover
disjoint queries, so together they use linear space.

Ranges with at most 8192 queries and lifetimes use a faster method with
a logarithmic factor bounded by that constant. Place each lifetime in a
binary time tree, taking unmatched first and last nodes on each level.
On entry to a node join its edges in a forest with union by vertex count
but no path compression. The path to a leaf then represents exactly that
query's connectivity. Undo the joins on leaving. This is the scheme of
the [rollback forest](../rollback-disjoint-set.md), extending the
union-by-size argument of CLRS 4th ed., §19.3, with a second sum for
the input vertices. Both methods report answers in the original order.

For T events, A additions and P peak distinct active pairs, the total
time is O(1+n+T log(P+2)+(Q+I) log(Q+2)). The space bound including
results is O(1+n+P+A+Q). Recursion occurs only inside the small ranges,
with at most 14 frames. If Q=0, skip both methods. Check the vertex,
answer and lifetime buffers before allocation.

Enumerate all 59,049 five-operation words over three nonloop pairs
and the three operations, retaining every legal trace and an isolate.
Rebuild by BFS on a raw edge multiset for each query. Include 2,049
seeded events with loops and reopened intervals (seed 3001), 8,192
parallel copies removed one by one and every possible single break
and restoration of a 4,099-vertex chain. Check late invalid removals
and vertex and array bounds. Run the same models with the contraction
down to single queries, and compare both methods on larger logs. The
[external replay](horizon.md#d30) uses snapshot connectivity. Its
timings describe the earlier version with one rollback forest.
