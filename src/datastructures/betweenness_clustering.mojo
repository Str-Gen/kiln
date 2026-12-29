"""Divisive edge clustering. See docs/betweenness-clustering.md."""

from std.math import isfinite

from .betweenness import edge_betweenness
from .undirected_components import UndirectedEdge, connected_components


@fieldwise_init
struct BetweennessCut(ImplicitlyCopyable):
    """One candidate before removal. Constant space and copy cost."""

    var edge_id: Int
    """Position in the original undirected edge list."""

    var score: Float64
    """Unnormalized score for unordered vertex pairs in this round."""


@fieldwise_init
struct BetweennessClusters(Copyable, Movable):
    """Owned result with O(1 + V + E) storage and copy cost."""

    var labels: List[Int]
    """Component per vertex, numbered by increasing minimum vertex."""

    var remaining: List[Int]
    """Surviving input edge IDs in increasing order."""

    var cuts: List[BetweennessCut]
    """Removed edges in chronological order, excluding the stopping candidate."""


def betweenness_clustering(
    n: Int,
    edges: List[UndirectedEdge],
    *,
    stop_when: Some[def(BetweennessCut, List[Int]) raises -> Bool],
) raises -> BetweennessClusters:
    """Recompute scores and propose the first maximum until stopped.

    Borrow the graph. Pass each candidate and the borrowed active IDs to
    stop_when once before removing it. True keeps it and finishes. No calls
    on an edgeless graph. Exact ties favor the least original ID.
    For r deletions use O((r + 1)(1 + V + E + V(V + E))) work and
    O(1 + V + E) space including output, plus callback costs.

    Raises:
        Error: Invalid graph, path count overflow or callback error.
            Earlier callback effects are preserved.
    """
    var active = edges.copy()
    var ids = List[Int](length=len(edges), fill_with=lambda i: i)
    var cuts = List[BetweennessCut]()
    while len(active):
        var scores = edge_betweenness(n, active)
        var best = 0
        for i in range(1, len(scores)):
            if scores[i] > scores[best]:
                best = i
        var candidate = BetweennessCut(ids[best], scores[best])
        if stop_when(candidate, ids):
            break
        cuts.append(candidate)
        _ = active.pop(best)
        _ = ids.pop(best)
    return BetweennessClusters(connected_components(n, active), ids^, cuts^)


def betweenness_clustering(
    n: Int, edges: List[UndirectedEdge], *, threshold: Float64
) raises -> BetweennessClusters:
    """Remove the highest-scoring edge while its score meets the threshold.

    Require a finite, nonnegative absolute threshold. Zero removes all
    edges, even loops. Otherwise the stop_when overload's input, ownership,
    error and complexity rules apply, with constant cost per decision.
    """
    if not isfinite(threshold) or threshold < 0:
        raise Error("expected a finite nonnegative threshold")

    def below(
        candidate: BetweennessCut, ids: List[Int]
    ) raises {threshold} -> Bool:
        return candidate.score < threshold

    return betweenness_clustering(n, edges, stop_when=below)
