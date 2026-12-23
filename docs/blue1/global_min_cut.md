# B29 · global min cut

global_min_cut(n, edges) reads undirected WeightedEdge capacities. Returns an owned GlobalCut with Int64 weight and Bool side by vertex. Requires two or more vertices, valid endpoints and nonnegative capacities including loops. Loops contribute nothing, parallel capacities add. Disconnected graphs yield a nontrivial zero cut. Ties are arbitrary. Invalid inputs, unsafe matrix sizes or an optimum outside Int64 raise.

Each phase grows a maximum-adjacency order. The last vertex t gives a minimum cut separating the last two groups s,t. To see this, fix any separating cut. At each vertex switching sides from its predecessor, crossing weight inside the prefix is at least that vertex’s attachment. This holds at the first switch. At the next switch, attachment to the prefix before the previous switch was bounded by the previous greedy choice, and all intervening attachments cross. Apply this at t. Contracting s,t preserves every other cut that keeps them together. Summing matrix entries therefore preserves remaining candidates. O(E+V³) time, O(V²) space. Even the sum of all capacities fits signed 128 bits under edge storage bounds. Scalar wide comparisons select one vertex at a time. Tests enumerate all subsets up to complements on five vertices and check the returned partition.

[Boost replay and timings](references.md#b29)
