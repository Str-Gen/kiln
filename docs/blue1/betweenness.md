# B31 · betweenness

betweenness(n, edges, normalized=False) borrows the validated undirected connected_components format and returns owned Float64 scores. For each unordered pair sum fractions of shortest paths through each internal vertex. Parallel edges distinguish paths. Loops and unreachable pairs contribute zero. Normalization divides by choose(n−1,2) including isolates. Below three vertices all scores are zero. Empty input works. Raise if a shortest-path count exceeds UInt64.

BFS finishes each previous level before counting paths into the next. In reverse order each predecessor gets its path fraction times one plus the successor’s dependency. This distributes each target’s unit credit once along shortest paths. Excluding the source and halving removes endpoints and reversed pairs. O(1+V(V+E)) work and O(1+V+E) memory. Scalar indirect sums preserve input order. Positive divisors and checked counts avoid nonfinite arithmetic. Conversion above 2⁵³ can round and long sums accumulate error. Native enumeration checks all five-vertex graphs within 1e−12 absolute, allowing rounding over tens of operations on scores ≤6.

[Boost replay and timings](references.md#b31)

[D39](edge_betweenness.md) shares the BFS and reverse traversal,
with a separate score per original edge. Both reuse the queue
and reset only discovered vertices for each source.
