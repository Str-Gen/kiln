"""Signed shortest paths and source-reachable negative-cycle detection."""

from datastructures import WeightedEdge, bellman_ford


def main() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 4),
        WeightedEdge(0, 2, 5),
        WeightedEdge(1, 2, -7),
        WeightedEdge(2, 3, 2),
    ]
    var result = bellman_ford(5, edges, 0)
    if not result.has_negative_cycle:
        for v in range(5):
            if result.reachable[v]:
                print(v, "distance:", result.distances[v])
            else:
                print(v, "unreachable")
    edges.append(WeightedEdge(3, 1, 1))
    print(
        "Reachable negative cycle:",
        bellman_ford(5, edges, 0).has_negative_cycle,
    )
