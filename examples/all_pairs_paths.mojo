"""Build a signed distance table and reconstruct a route."""
from datastructures import WeightedEdge, floyd_warshall


def main() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 4),
        WeightedEdge(1, 2, -2),
        WeightedEdge(0, 2, 7),
        WeightedEdge(2, 3, 3),
    ]
    var routes = floyd_warshall(5, edges)
    if routes.has_negative_cycle:
        print("No distance table: graph contains a negative cycle")
        return
    print("Distance 0 -> 3:", routes.distance(0, 3).value())
    print("Route 0 -> 3:", routes.path(0, 3))
    print("Vertex 4 reachable from 0:", Bool(routes.distance(0, 4)))
