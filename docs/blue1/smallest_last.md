# D34 · Smallest-last order

[Example](../../examples/smallest_last.mojo) · [Native contracts](../../tests/test_smallest_last.mojo)

`smallest_last_order(g)` borrows a [SimpleUndirectedGraph](core_numbers.md).
The returned SmallestLastOrder owns its fields. `order` is the
vertex permutation in **reverse removal order**. Read it left to
right for greedy coloring, right to left to replay minimum-degree
deletions. `removal_degree[v]` gives v's remaining degree at deletion,
equivalently the number of its neighbors to its left in order.

`degeneracy` is the maximum removal degree. The first `witness_size`
vertices in order induce a subgraph of that minimum degree. Take
the largest qualifying prefix. An edgeless graph has degeneracy zero
and uses the entire vertex set as witness. For no vertices both Lists
are empty and both scalars zero. The result remains independent of
the graph. Its guarantees describe the fields before caller edits.

## Certificates and review

Use the [D33 degree buckets](core_numbers.md) with the same linear
time bound and most-recent-insertion tie rule. The initial insertions
are in increasing vertex order. Moves use the row order in g.
Reversing the deletions gives each vertex exactly its recorded
number of earlier neighbors. Any nonempty subgraph has a first
vertex deleted. At that step its degree within that subgraph
is at most its recorded degree. Thus every subgraph has minimum
degree at most the reported maximum. Retaining the size at the
**first** attainment of that maximum gives a matching lower bound
and the largest possible prefix witness. Repeated ties must
leave that size unchanged.

Time is O(V+E+1), with four V-element Int arrays in the buckets
and two more in the result. Result copying costs O(V+1). Bounds
follow from the prepared graph and every degree is below V.
The pinned stdlib has no corresponding order. Native tests scan
the entire remaining graph before each deletion, check the exact
permutation, repeatability, witness and maximum core number on
all 33,868 simple graphs through six vertices. They replay 80
additional edge sequences from seed 3401 in both directions. A
32-clique with a path to vertex 32,767 plus one isolate tests
a long wait before the first maximum. A deep copy survives
destructive edits. See [measurements](horizon.md#d34).
