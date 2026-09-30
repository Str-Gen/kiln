"""Shortest directed routes and an undirected minimum connection network."""

from datastructures import WeightedEdge, dijkstra, kruskal


def main() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 7),
        WeightedEdge(0, 2, 2),
        WeightedEdge(2, 1, 1),
        WeightedEdge(1, 3, 3),
        WeightedEdge(2, 3, 9),
    ]
    var paths = dijkstra(5, edges, 0)
    print("Distances from 0 (-1 unreachable):", paths.distances)
    print("Predecessor edges:", paths.parent_edges)
    var forest = kruskal(5, edges)
    print("Undirected forest edge indices:", forest.edge_indices)
    print("Total weight:", forest.total_weight)
    print("Components (including isolated vertices):", forest.component_count)
