# D104 · Maximum-weight independent vertices

[Example](../../examples/forest_independent_set.mojo) · [Native contracts](../../tests/test_forest_independent_set.mojo)

`forest_independent_set(parents, weights)` borrows two equally
sized Lists, with one signed Int per vertex and −1 for roots.
Reject mismatches, bad IDs, cycles and unrepresentable buffers.
The owned result gives increasing `vertices` and signed 128-bit
`weight`. Empty input or only nonpositive weights select the
empty set of weight zero. Ties exclude the current subtree root
if it is free to be chosen. No references escape.

Use the dynamic programming principle of CLRS fourth edition,
chapter 14. In reverse [forest preorder](../tree-queries.md),
the best weight including a vertex is its own weight plus all
child optima conditioned on skipping those children. Excluding
it allows each child to choose independently between its two
states. Disjoint child subtrees ensure every choice is feasible
and all optima are covered. Sum root optima across components.
Visit parents first to replay the same choices, forcing a child
out when its parent was included. A final ID scan orders the
witness without sorting. Every intermediate adds at most n
distinct Int terms after widening.

O(n+1) worst time and storage, iterative throughout. Tests
enumerate every vertex subset for all increasing forests through
five vertices with all ternary weights. Check the actual chosen
vertices for order, independence and weight. Include relabelling,
ties, signed limits and a long path. The pinned stdlib supplies
List. No matching Boost operation was identified.
