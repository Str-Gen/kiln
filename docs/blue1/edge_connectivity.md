# D43 · Global edge connectivity

[Example](../../examples/edge_connectivity.mojo) · [Native contracts](../../tests/test_edge_connectivity.mojo)

`edge_connectivity(n, edges)` borrows an undirected multigraph
with dense vertex IDs in [0,n). Return an owned EdgeCut.
`len(cut)` gives the minimum number of edge deletions to
disconnect the graph. `cut.edge_indices` lists those original
positions in increasing order. Parallel copies count separately.
Loops never cross a cut. The n flags of `cut.side` describe one
side containing vertex zero whenever it exists. Every crossing
edge appears and no other edge does.

Disconnected input returns zero and marks the component of
vertex zero. For n < 2 use the convention zero with all vertices
marked. Only for n ≥ 2 is a nontrivial partition possible.
A minimum cut need not be unique. Invalid sizes or endpoints
raise. No references escape. Copying produces an independent
snapshot. Editing its fields may invalidate the certificate.

## Proof and bounds

Mark the component of zero and return immediately on disconnection.
A vertex of minimum nonloop degree δ gives a cut of size δ.
Compute also the largest multiplicity M between distinct vertices
with a row stamp per neighbor. For a smaller side of size k the
internal edges account for at most Mk(k−1) degree units. Its cut
therefore has size at least k(δ−M(k−1)), which is at least δ when
δ ≥ M floor(n/2). Test by division to avoid overflow. A connected
graph also needs at least one deletion. Then use [B21](graph_blocks.md)
to find a bridge, if one exists, and traverse with that edge
omitted to obtain the partition. In the absence of bridges
connectivity is at least two.

For unresolved cases, give every nonloop edge unit weight and
run the contraction core of [B29](global_min_cut.md). Parallel
copies add up, so the weight of a cut equals the number of
crossing original edges. Its minimum over all nontrivial
partitions is the edge connectivity. Keep the degree cut if it is
equally small. Orient the result toward vertex zero and collect
every crossing edge ID once.

Storage is O(V+E+1). Copies take O(1+V+cut size). The degree,
component and bridge cases take O(V+E+1) time. Otherwise at most
V−1 maximum-adjacency scans take O(VE+V² log V) worst-case time.

## Review

Enumerate all edge deletion masks on 729 four-vertex multigraphs
and all 1,024 simple five-vertex graphs. Verify disconnection,
restoration by each witness edge and exact crossing identities.
Compare 192 larger seeded cases (4301) against B29 using unit
weights, and 150 cases (7302) on up to 32 vertices with unit
maximum flows, which share no code with contraction. Also join two 7-cliques by 1 through 5 parallel edges,
test 16,384 parallel copies on two vertices, loops, reversed edge
order and a cycle of 32,768 vertices before and after a break.
There is no matching pinned stdlib solver. See
[measurements](horizon.md#d43).
