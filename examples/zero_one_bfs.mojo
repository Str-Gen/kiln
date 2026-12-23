from datastructures import WeightedEdge, zero_one_bfs


def main() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 1),
        WeightedEdge(0, 2, 0),
        WeightedEdge(2, 1, 0),
    ]
    var result = zero_one_bfs(4, edges, 0)
    print(result.distances)
    print(result.parent_edges)
