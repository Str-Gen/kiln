from datastructures import WeightedEdge, global_min_cut


def main() raises:
    var links: List[WeightedEdge] = [
        WeightedEdge(0, 1, 7),
        WeightedEdge(1, 2, 2),
    ]
    print(global_min_cut(3, links).weight, global_min_cut(4, links).weight)
