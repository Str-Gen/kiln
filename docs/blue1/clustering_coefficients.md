# D114 · Clustering coefficients

[Example](../../examples/clustering_coefficients.mojo) · [Native contracts](../../tests/test_clustering_coefficients.mojo)

Borrow a [simple undirected graph](core_numbers.md). The result owns
a Float64 list in vertex order and two Float64 summaries. Copies
cost O(1+V). Zero denominators give zero, including both summaries
of an empty graph. Vertices of degree below two have coefficient
zero and count towards the mean.

For degree d there are d(d−1)/2 unordered pairs of neighbors.
Each closed pair corresponds to exactly one incident triangle.
Divide the [D113](triangle_counts.md) count by that denominator
for each local coefficient. The mean is the vertex average.
Transitivity weights by pair count, dividing three times the
triangle total by the sum of denominators. Each pair of distinct
edges contributes at most one wedge, so E² bounds both exact
UInt128 numerators and denominators before Float64 conversion.

Inputs are integers. Denominators are at least one whenever
division runs. Counts remain far below the Float64 exponent limit.
Conversion can round counts beyond 2⁵³. Use compensated summation
for the mean. Tests allow absolute 1e−14 on [0,1] and no relative
allowance near zero. This covers 33 rounded additions of unit
ratios and division in the direct model. It is a fixture bound.
The [Boost replay](horizon.md#d114) compares local ratios and
transitivity bit by bit.

D113 dominates O(1+V+E√E) time and O(1+V+E) peak memory. Keep
one V-entry result array and the per-vertex counts after D113's
scratch is released. Tests directly inspect unordered neighbor
pairs on all graphs through five vertices, a clique, a cycle,
a star and isolated vertices.
