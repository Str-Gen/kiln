from datastructures import WeightedEdge, prim


def main() raises:
    var cables: List[WeightedEdge] = [
        WeightedEdge(0, 1, 7),
        WeightedEdge(1, 2, 2),
        WeightedEdge(0, 2, 4),
    ]
    var forest = prim(4, cables)
    print(forest.total_weight, forest.component_count)
