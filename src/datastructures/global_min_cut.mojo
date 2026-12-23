"""Dense Stoer-Wagner contraction. See docs/blue1/global_min_cut.md."""
from std.collections import Span
from std.sys import size_of
from .weighted_graph_algorithms import WeightedEdge, _check_weighted_input


@fieldwise_init
struct GlobalCut(Copyable, Movable):
    var weight: Int64
    var side: List[Bool]


def global_min_cut(n: Int, edges: List[WeightedEdge]) raises -> GlobalCut:
    comptime Wide = SIMD[DType.int128, 1]
    _check_weighted_input[True](n, Span(edges))
    if n < 2 or n > Int.max // size_of[Wide]() // n:
        raise Error("invalid cut size")
    var matrix = List[Wide](length=n * n, fill=0)
    for e in edges:
        var u = e.source
        var v = e.destination
        if u != v:
            matrix[u * n + v] += Wide(e.weight)
            matrix[v * n + u] += Wide(e.weight)
    var live = List[Bool](length=n, fill=True)
    var side = List[Bool](length=n, fill=False)
    var group = List[Int]()
    for i in range(n):
        group.append(i)
    var best = Wide.max
    for phase in range(n - 1):
        var available = live.copy()
        var score = List[Wide](length=n, fill=0)
        var prev = 0
        for step in range(n - phase):
            var t = -1
            for i in range(n):
                if available[i] and (t < 0 or score[i] > score[t]):
                    t = i
            available[t] = False
            if step + 1 == n - phase:
                if score[t] < best:
                    best = score[t]
                    for i in range(n):
                        side[i] = group[i] == t
                live[t] = False
                for i in range(n):
                    if group[i] == t:
                        group[i] = prev
                    if live[i] and i != prev:
                        matrix[prev * n + i] += matrix[t * n + i]
                        matrix[i * n + prev] = matrix[prev * n + i]
            else:
                for i in range(n):
                    if available[i]:
                        score[i] += matrix[t * n + i]
                prev = t
    if best > Wide(Int64.max):
        raise Error("minimum cut overflow")
    return GlobalCut(Int64(best), side^)
