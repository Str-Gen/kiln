from datastructures import WeightedEdge, bidirectional_dijkstra


def main() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 2, 11),
        WeightedEdge(1, 2, 5),
        WeightedEdge(0, 1, 4),
    ]
    var path = bidirectional_dijkstra(3, edges, 0, 2)
    print(
        path.value().vertices, path.value().edge_ids, Int(path.value().weight)
    )
