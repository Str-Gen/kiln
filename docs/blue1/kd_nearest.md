# D126 · Best-first planar nearest neighbors

[Example](../../examples/kd_nearest.mojo) · [Native contracts](../../tests/test_kd_nearest.mojo)

Call `kd_nearest(tree, point, k)` on a borrowed [D125
tree](kd_tree.md). Validate the query in ±10⁹ even when k or
the tree size is zero. Reject negative k. Return an owned
KDNearest with exactly min(k,n) PointNeighbor entries ordered
by squared distance then original input ID. Duplicates remain
distinct. Empty output has zero visits and no pending boxes.
Copies cost O(1+output size).

The lower bound for a subtree is the sum of squared axis gaps
to its box. Each gap is zero inside that axis interval. Every
contained point is at least that far, and all squared distances
fit Int by the [D121 bounds](closest_pair.md). Use two
[priority queues](../queue-adapters.md). The pending queue
pops the smallest bound. The retained queue pops the worst
(distance, ID) pair among the best k points tested so far.
A new point replaces that worst entry exactly when it is
better. Once full, the cutoff distance can only decrease.

Discard a box only when its bound strictly exceeds the cutoff.
Equality can hide a smaller ID. Once the smallest pending bound
exceeds the cutoff, remaining subtrees cannot improve the answer.
Reverse the retained heap's pop order for sorted output.

Visited counts tested points. peak_pending counts the maximum
simultaneously queued boxes. Each node enters at most once.
For v visits, at most 1+2v bounds are generated and both heap
sizes are O(1+v). Worst time O(1+n log(n+1)) including extraction
and amortized growth. Peak O(1+n) including at most n pending
boxes and min(k,n) retained neighbors. No reservation depends
on unbounded k. Equal points can force n visits even for k=1.

Tests compare 8,127 queries across 129 sizes against complete
stable sorted scans. Separate cases cover symmetric
ties, 4,097 coincident points, maximum gaps and k through Int.max.
[Comparison](horizon.md#d126).
