"""Exact subset matching. See docs/blue1/weighted_matching.md."""

from std.bit import count_trailing_zeros
from .weighted_graph_algorithms import WeightedEdge

comptime _Wide = SIMD[DType.int128, 1]


@fieldwise_init
struct WeightedMatching(Copyable, Movable):
    """Owned mate and original edge ID at each vertex, or both −1.

    A required but impossible perfect matching has feasible=False, zero
    total and all vertices exposed. Copy and storage are O(1+n).
    """

    var feasible: Bool
    var total_weight: _Wide
    var mate: List[Int]
    var edge_ids: List[Int]


def _choice(
    mask: Int,
    n: Int,
    ids: List[Int],
    adj: List[Int],
    edges: List[WeightedEdge],
    best: List[_Wide],
    perfect: Bool,
) -> Tuple[_Wide, Int]:
    # The least vertex can only pair with a larger vertex in this set.
    var u = Int(count_trailing_zeros(UInt64(mask)))
    var rest = mask & (mask - 1)
    var weight = _Wide.min if perfect else best[rest]
    var partner = -1
    var available = rest & adj[u]
    while available:
        var v = Int(count_trailing_zeros(UInt64(available)))
        available &= available - 1
        var other = best[rest ^ (1 << v)]
        if other != _Wide.min:
            var id = ids[u * n + v]
            var candidate = other + _Wide(edges[id].weight)
            if candidate > weight:
                weight = candidate
                partner = v
    return weight, partner


def weighted_matching(
    n: Int, edges: List[WeightedEdge], *, require_perfect: Bool = False
) raises -> WeightedMatching:
    """Maximize undirected weight, optionally requiring all vertices paired.

    Borrow input. Reject n outside [0,22] and endpoints outside [0,n).
    Ignore loops. Ties at the least vertex prefer exposure, then the
    smallest mate, then earliest maximum-weight parallel edge. Empty is
    feasible. O(1+E+n²+n·2^n) worst-case time, O(n²+2^n) space.
    """
    if n < 0 or n > 22:
        raise Error("weighted subset matching requires 0 to 22 vertices")
    var ids = List[Int](length=n * n, fill=-1)
    var adj = List[Int](length=n, fill=0)
    for i in range(len(edges)):
        ref e = edges[i]
        var u = min(e.source, e.destination)
        var v = max(e.source, e.destination)
        if u < 0 or v >= n:
            raise Error("weighted matching endpoint out of range")
        if u == v:
            continue
        var at = u * n + v
        if ids[at] < 0 or e.weight > edges[ids[at]].weight:
            ids[at] = i
            adj[u] |= 1 << v
    var mate = List[Int](length=n, fill=-1)
    var edge_ids = List[Int](length=n, fill=-1)
    if require_perfect and n % 2:
        return WeightedMatching(False, 0, mate^, edge_ids^)
    var limit = 1 << n
    var best = List[_Wide](capacity=limit)
    best.append(0)
    for m in range(1, limit):
        var value, _ = _choice(m, n, ids, adj, edges, best, require_perfect)
        best.append(value)
    var mask = limit - 1
    var score = best[mask]
    if score == _Wide.min:
        return WeightedMatching(False, 0, mate^, edge_ids^)
    # Replay only the chosen subproblems to avoid a decision table.
    while mask:
        var u = Int(count_trailing_zeros(UInt64(mask)))
        var _, v = _choice(mask, n, ids, adj, edges, best, require_perfect)
        mask &= mask - 1
        if v >= 0:
            mate[u] = v
            mate[v] = u
            edge_ids[u] = ids[u * n + v]
            edge_ids[v] = edge_ids[u]
            mask ^= 1 << v
    return WeightedMatching(True, score, mate^, edge_ids^)
