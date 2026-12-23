# D115 · Component eccentricities

[Example](../../examples/eccentricities.mojo) · [Native contracts](../../tests/test_eccentricities.mojo)

Borrow a [simple undirected graph](core_numbers.md). Results
own all lists. A copy takes O(1+V) time and space. The labels
index components in order of their smallest vertex. For each
source, distances stores its eccentricity and farthest the
smallest ID attaining it in that component. A singleton has
eccentricity, radius and diameter zero and is its own witness
and sole center. Empty input yields four empty lists. Reject
unrepresentable component storage before allocation.

One FIFO traversal per source discovers vertices in minimum
hop order (CLRS fourth edition §20.2). Mark at enqueue so each
vertex enters once. Reuse an order array and a distance array,
clearing only the preceding search's visited entries. The first
source in a component labels precisely its reachable vertices.
Take the maximum distance within each search, then track the
minimum and maximum of those maxima as radius and diameter.
One final ascending scan selects every radius witness as a center.

For component sizes Vc and Ec, total time is O(1+Σ Vc(Vc+Ec)).
At most Σ 2VcEc incidences are examined. Peak BFS storage is
two V-entry Int arrays. Results hold three V-entry lists, at
most V component records and at most V center IDs across all
components. O(1+V) space overall beyond the input. No distance
matrix is retained. Tests compare Floyd–Warshall distances for
all masks through five vertices, interleaved components, ties
and 32,769 isolated vertices. [Comparison](horizon.md#d115).
