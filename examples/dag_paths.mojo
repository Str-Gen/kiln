from datastructures import WeightedEdge, dag_paths


def main() raises:
    var links: List[WeightedEdge] = [
        WeightedEdge(0, 1, -2),
        WeightedEdge(1, 2, 7),
    ]
    var paths = dag_paths(4, links, 0)
    print(paths.distances[2], paths.reachable[3])
