# D33 · Core numbers

[Example](../../examples/core_numbers.mojo) · [Native contracts](../../tests/test_core_numbers.mojo)

`SimpleUndirectedGraph(n, edges)` borrows a List of UndirectedEdge.
Use IDs in [0,n). Reject loops so no vertex can be
its own neighbor. Collapse parallel and reversed duplicates, keeping
the first occurrence in each neighbor list. The result owns its
adjacency. Input mutation cannot change it. `vertex_count()` and
`edge_count()` return n and the number of distinct undirected pairs.
`degree(v)` counts distinct neighbors. `neighbors(v)` borrows
their read-only span in insertion order. Invalid vertices raise.
These operations take O(1). End the borrow before replacing, moving
or destroying the graph. Empty graphs and isolated vertices are
valid.

`core_numbers(g)` returns a new Int List indexed by vertex. A vertex's
core number is the greatest k such that it belongs to a subgraph
of minimum degree at least k. Isolates have number zero. Empty input
returns an empty List. Target O(V+E+1) worst-case work and O(V+1)
scratch on the prepared graph. The algorithm is scalar.

## Representation and proof

Start with the incidence lists of CLRS fourth edition §20.1.
[The multigraph traversal](undirected_components.md) first validates
n, M input edges and their endpoints. After that, scan each row u
once, storing u as a stamp for each neighbor as it enters the new
row. This keeps both directions, counts only the direction u < v
and avoids sorting. Construction costs O(V+M+1) time and temporary
space. The graph and a deep copy each cost O(V+E+1) space for E
distinct pairs. All counts fit Int. The incidence bounds cover
the outer List, both references per input edge, doubled row
capacities, and the vertex-sized Int arrays. Allocation still
requires sufficient memory.

Keep the live vertices in V doubly linked buckets indexed by
exact remaining degree. Unlink the head of the least occupied
degree, then move each live neighbor down one degree. Each move
unlinks and inserts at the head in O(1). A negative degree marks
a removed vertex, so an incident pair incurs exactly one move.
The scan pointer can decrease by at most one per move and stays
in [0,V) while any vertex remains. All forward scans together
therefore cost O(V+E+1). The buckets occupy four Int arrays of
length V. The output adds one more. Empty input skips extraction.

Assign each removed vertex the running maximum k of removal
degrees. At the step giving that maximum, the then live induced
subgraph had minimum degree k and contained the vertex. Conversely,
if the vertex belonged to a subgraph of higher minimum degree,
the first removal from that subgraph would already have forced
the maximum higher. These bounds pin down the core number exactly.

## Review

The tests restart independent pruning for every k from zero to
V on all 33,868 simple graphs through six vertices. They also
use the pinned Set to check symmetric distinct adjacency, test
insertion order and input destruction, and combine a star with
32,768 leaves, a 65-clique and an isolate. A review of the
singleton bucket case checked the head, predecessor and successor
after removal. Even a high-degree star cannot push a live neighbor
below degree zero. The pinned stdlib supplies List, Span and Set
but no matching core decomposition. See [measurements](horizon.md#d33).
