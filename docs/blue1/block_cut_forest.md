# D32 · Block-cut forest and single-vertex failures

[Example](../../examples/block_cut_forest.mojo) · [Native contracts](../../tests/test_block_cut_forest.mojo)

`BlockCutForest(n, edges)` borrows the same undirected multigraph as
[B21](graph_blocks.md). The result owns an expanded block-cut forest.
`vertex_count()` is n and `block_count()` is the number of edge
blocks B. Original vertices keep IDs [0,n). A block gets one node
in [n,n+B). Connect a vertex once to each block containing it.
This retains every ordinary vertex as well as articulation vertices.
Isolates remain isolated and every loop is a separate leaf block.
Parallel nonloop copies lie in the same block.

`forest()` borrows the [RootedForest](../tree-queries.md) read-only.
Each connected component is rooted at its least original vertex.
The borrow ends before moving, replacing or destroying the owner.
`block_node(i)` returns the node for input edge position i.
`is_articulation(v)` says whether deletion increases the component
count in the original graph. Do not infer this from forest degree
when loops are present. These accessors take O(1).

`connected_after_removal(a,b,x)` asks if a and b are present and
connected after deleting x and all its incident edges. A removed
endpoint gives False. A surviving self-pair gives True.
`separates(a,b,x)` is True only for surviving endpoints connected
before deletion and disconnected afterwards. Each query is independent.
Vertex and edge arguments outside their respective ranges raise,
including any access in the empty graph. Changing the original
edges later leaves the snapshot unchanged.

## Proof and review

Start with the iterative low links in B21 and the DFS forest
properties in CLRS 4th ed., §20.3. Group incidences by original
vertex and stamp each visited block with that vertex to suppress
repeats. Distinct nonloop blocks can meet in at most one vertex.
A cycle of distinct blocks would supply alternate paths through
their common vertices, so their union would be one block. The
incidence graph is therefore a forest. Loop nodes add only leaves.
An original path lifts to this forest. Conversely, within a
nonloop block, surviving endpoints can still reach each other after
deleting any one vertex. For a bridge this holds whenever both
endpoints survive. Therefore an incidence path avoiding x is
equivalent to a surviving original path.

Root the incidence forest iteratively. In preorder the descendants
of each child form a contiguous interval. Store child starts at
each original vertex x in preorder. For a strict descendant, the
last child start at or before its position identifies the branch
after removal. All vertices on the parent side share a separate
branch. Originally connected surviving endpoints are separated
exactly when x lies in their tree and their branches differ.
Use B21's articulation flags for the early exit, since a leaf loop
must never be counted as a surviving side.

There are at most E block nodes and 2E incidences. Validate graph
bounds and the combined node count before creating forest rows.
Construction, storage and independent copy take O(V+E+1) under
the standard allocation model. Allocation failure follows List.
Queries use O(1) scratch and O(log(degree(x)+2)) worst-case time
for two binary searches. Non-articulation, absent and unrelated
cases take O(1).

Test every triple in 729 nonloop multiplicity patterns on four
vertices crossed with 16 loop masks, plus all 1,024 simple graphs
on five vertices. Recompute transitive closure after each deletion
with bit masks, validate all incidence links and check each root.
Also exercise two loops on one vertex, an empty forest, invalid
IDs and 32,769-vertex paths and stars. The [external replay](horizon.md#d32)
covers simple graphs only.
