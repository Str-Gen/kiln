# B21 · graph blocks

graph_blocks(n, edges) borrows the same validated multigraph as connected_components. GraphBlocks owns articulation flags by vertex and bridge flags and dense block IDs by input edge position. IDs have no ordering guarantee. Each loop forms a singleton block, parallel copies share a block and isolates generate none. Empty input yields empty lists.

Each explicit DFS frame advances its List cursor once per incidence. low records earliest discovery reachable down tree edges then up at most one back edge. Skipping only the incoming ID preserves parallel returns. When a child cannot reach above its parent, pending edges through that tree edge close one maximal block. Strict inequality makes that edge a bridge. A nonroot parent then separates a subtree, while a root needs multiple children. Each edge enters and leaves the stack at most once, giving O(V+E+1) time and storage. Irregular dependencies favor scalar traversal. Set counts after deletion check every simple graph on five vertices.

[Boost replay and timings](references.md#b21)
