"""Undirected clustering. See docs/blue1/clustering_coefficients.md."""

from .simple_undirected_graph import SimpleUndirectedGraph
from .triangle_counts import triangle_counts, _Count


@fieldwise_init
struct ClusteringCoefficients(Copyable, Movable):
    """Owned local ratios, their vertex mean and the closed fraction of all wedges.
    """

    var local: List[Float64]
    var mean: Float64
    var transitivity: Float64


def clustering_coefficients(
    g: SimpleUndirectedGraph,
) raises -> ClusteringCoefficients:
    """Count unordered neighbor pairs. Use zero for every empty denominator.

    Include degree-zero and degree-one vertices in the mean. Borrow g.
    O(1+V+E√E) time and O(1+V+E) space. Empty gives no local entries.
    """
    var n = g.vertex_count()
    var t = triangle_counts(g)
    var local = List[Float64](capacity=n)
    var wedges = _Count(0)
    var total = Float64(0)
    var correction = Float64(0)
    for u in range(n):
        var d = g.degree(u)
        var ratio = Float64(0)
        if d >= 2:
            var count = _Count(d) * _Count(d - 1) // 2
            wedges += count
            ratio = Float64(t.per_vertex[u]) / Float64(count)
        local.append(ratio)
        var adjusted = ratio - correction
        var next = total + adjusted
        correction = (next - total) - adjusted
        total = next
    var global_ratio = Float64(3 * t.total) / Float64(
        wedges
    ) if wedges else Float64(0)
    return ClusteringCoefficients(
        local^, total / Float64(max(n, 1)), global_ratio
    )
