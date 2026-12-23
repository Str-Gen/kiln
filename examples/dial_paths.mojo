from datastructures import WeightedEdge, dial_paths


def main() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 7),
        WeightedEdge(1, 2, 7),
        WeightedEdge(2, 3, 7),
    ]
    var result = dial_paths(5, edges, 0, 7)
    print(result.distances, result.parent_edges)
