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

Use the [rollback forest](../rollback-disjoint-set.md), extending
the union-by-size argument of CLRS 4th ed., §19.3. Path compression
would introduce unlogged parent changes. Each successful join saves
the two roots and the child's old size. Undoing in reverse restores
both roots and the component count. Even a deep traversal needs at
most n−1 simultaneous successful joins for n positive.

Map each canonical endpoint pair to its current interval and positive
multiplicity using OrderedMap. Count only query positions when
recording interval endpoints. Start at the next query when the first
copy is added and end just before the next query after the last removal.
An unclosed interval ends after the final query. This gives exactly
the active query set even for many updates between queries. Validate
all removals, including loops and logs with no queries.

Place each nonloop interval in a binary time tree over the Q queries,
padding to a power of two. At each level take the unmatched first
and last nodes and move the aligned interior up one level. The
disjoint chosen subtrees cover the interval exactly once. On entry
to each node save the current rollback depth and join its edges.
The path to a leaf therefore represents precisely that query's
connectivity. Return from each node by restoring its saved depth.
Left-first traversal reports answers in the original order.

For T events, A additions, P peak distinct active pairs, I nonempty
nonloop lifetimes and H stored interval references, H is
O(I log(Q+2)). Allow O(log(Q+2)) index steps even for a long
interval covered by one aligned node. The total time is
O(1+n+T log(P+2)+I log(Q+2)+(Q+H) log(n+2)).
The space bound including results is O(1+n+P+A+Q+H), with
O(log(Q+2)) recursive frames. If Q=0, skip the forest and tree.
Check the largest rollback buffer before allocation, reserve A
intervals, and require room for 4Q List descriptors. This also covers
the smaller Q-answer buffer on this layout. A tree row stores at most
A Int indices, with doubled capacity bounded by the lifetime budget.

Enumerate all 59,049 five-operation words over three nonloop pairs
and the three operations, retaining every legal trace and an isolate.
Rebuild by BFS on a raw edge multiset for each query. Include 2,049
seeded events with loops and reopened intervals (seed 3001), 8,192
parallel copies removed one by one and every possible single break
and restoration of a 4,099-vertex chain. Check late invalid removals
and vertex and array bounds. The [external replay](horizon.md#d30)
uses snapshot connectivity.
