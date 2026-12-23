"""Certified smallest-last order. See docs/blue1/smallest_last.md."""

from .core_numbers import _DegreeBuckets
from .simple_undirected_graph import SimpleUndirectedGraph


@fieldwise_init
struct SmallestLastOrder(Copyable, Movable):
    """Owned reverse deletion order with degrees indexed by vertex.

    The prefix of length witness_size induces minimum degree degeneracy.
    For the empty graph both are zero. O(V+1) space and independent copy.
    """

    var order: List[Int]
    var removal_degree: List[Int]
    var degeneracy: Int
    var witness_size: Int


def smallest_last_order(g: SimpleUndirectedGraph) raises -> SmallestLastOrder:
    """Borrow g. Return a coloring order and a degeneracy certificate.

    O(V+E+1) worst-case time with O(V+1) scratch and result. Ties use
    the most recent insertion into the minimum nonempty degree bucket.
    """
    var n = g.vertex_count()
    var buckets = _DegreeBuckets(g)
    var order = List[Int](length=n, fill=0)
    var degrees = List[Int](length=n, fill=0)
    var best = 0
    var witness = n
    for i in range(n - 1, -1, -1):
        var v, d = buckets.take_min(g)
        order[i] = v
        degrees[v] = d
        if d > best:
            best = d
            # At this step exactly the vertices in order[:i+1] remain.
            witness = i + 1
    return SmallestLastOrder(order^, degrees^, best, witness)
