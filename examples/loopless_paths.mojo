from datastructures import WeightedEdge, loopless_paths


def main() raises:
    var g: List[WeightedEdge] = [
        WeightedEdge(0, 2, 5),
        WeightedEdge(0, 1, 1),
        WeightedEdge(1, 2, 2),
        WeightedEdge(0, 1, 1),
    ]
    var paths = loopless_paths(3, g, 0, 2, 4)
    for path in paths:
        print(Int(path.weight), path.edge_ids)
