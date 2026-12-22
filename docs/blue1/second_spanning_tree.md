# D120 · Minimum distinct spanning tree

[Example](../../examples/second_spanning_tree.mojo) · [Native contracts](../../tests/test_second_spanning_tree.mojo)

Borrow directed WeightedEdge records as undirected edges. A
different input ID makes a different edge even with equal weights
or reversed endpoints. Return None if the graph has fewer than
two spanning trees, including empty, singleton and disconnected
cases. Ignore loops. Reject invalid endpoints, graph sizes and
unrepresentable lifting tables. The result owns two ID lists.
The first follows [Kruskal](../weighted-graph-algorithms.md)
order (weight, ID). The second replaces the removed edge with
the added one in place. Equal total weight is allowed. Minimize
(weight, added ID, removed ID). Copies take O(1+V).

Share Kruskal's checked selection before its public Int64 sum
check. Accumulate in signed 128 bits. The graph limits bound
even V+1 signed Int64 terms inside this range. Root the chosen
tree T at zero. For each [binary lifting](../tree-queries.md)
jump store a heaviest edge ID, using smaller ID on equal weight.
Two half-jumps compose by taking the heavier. The two paths
to the LCA decompose into full jumps according to depth
differences, so each non-tree edge e finds a maximum-weight
edge on its fundamental cycle in O(log(V+1)) time. Replacing
that edge keeps a tree and minimizes the weight for that e.

For any alternative U choose e in U outside T. The path in T
between e's endpoints contains an edge f crossing the cut made
by deleting e from U. Since U−e+f is a tree, it weighs at least
as much as T. Thus T+e−f costs at most U. Removing the heaviest
path edge does at least as well. This proves that searching
these single exchanges suffices even for tied minimum trees.

For connected graphs test at most E−V+1 non-tree candidates.
Peak storage is O(1+E+V log(V+1)), including two V times
(1+floor(log₂ V)) Int tables, E membership bits stored as Bool
entries and 2(V−1) tree incidence IDs. Total worst time
O(1+V log(V+1)+E log(E+1)) including Kruskal. Tests enumerate
every tree subset for 729 signed four-vertex choices and 256
seeded multigraphs, signed extremes, equal costs and a long
cycle. [Boost re-solves](horizon.md#d120).
