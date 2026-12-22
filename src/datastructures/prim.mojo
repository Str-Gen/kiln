"""Indexed Prim forest. See docs/blue1/prim.md."""
from .weighted_graph_algorithms import (
    _check_weighted_input,
    WeightedEdge,
    MinimumSpanningForest,
)
from .indexed_priority_queue import IndexedPriorityQueue


def prim(n: Int, edges: List[WeightedEdge]) raises -> MinimumSpanningForest:
    """Minimum forest with original edge IDs and checked total."""
    _check_weighted_input(n, Span(edges))
    var adj = List[List[Int]](capacity=n)
    for _ in range(n):
        adj.append(List[Int]())
    for i in range(len(edges)):
        ref e = edges[i]
        if e.source != e.destination:
            adj[e.source].append(i)
            adj[e.destination].append(i)
    var queue = IndexedPriorityQueue[Int64](n)
    var done = List[Bool](length=n, fill=False)
    var incoming = List[Int](length=n, fill=-1)
    var selected = List[Int]()
    var count = 0
    comptime Wide = SIMD[DType.int128, 1]
    var total = Wide(0)
    for root in range(n):
        if done[root]:
            continue
        count += 1
        queue.insert(root, 0)
        while len(queue):
            var u = queue.pop_min().id
            done[u] = True
            if incoming[u] >= 0:
                selected.append(incoming[u])
                total += Wide(edges[incoming[u]].weight)
            for i in adj[u]:
                ref e = edges[i]
                var v = e.destination if e.source == u else e.source
                if done[v]:
                    continue
                if incoming[v] < 0:
                    incoming[v] = i
                    queue.insert(v, e.weight)
                elif e.weight < edges[incoming[v]].weight:
                    incoming[v] = i
                    queue.change_priority(v, e.weight)
    if total < Wide(Int64.min) or total > Wide(Int64.max):
        raise Error("forest cost out of range")
    return MinimumSpanningForest(selected^, Int64(total), count)
