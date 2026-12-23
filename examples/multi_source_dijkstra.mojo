"""Choose the nearest depot, preferring the first source on ties."""

from datastructures import MultiSourceDijkstra, WeightedEdge


def main() raises:
    comptime E = WeightedEdge
    var graph = MultiSourceDijkstra(
        5, [E(0, 2, 2), E(1, 2, 2), E(2, 3, 1), E(3, 2, 0)]
    )
    graph.search([1, 0])
    var saved = graph.result().copy()
    print(saved.distances)
    print(saved.owners)
    print(saved.edge_path_to(3))
    graph.search([0, 1])
    print(graph.result().edge_path_to(3))
