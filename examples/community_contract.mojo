from datastructures import CommunityGraph, CommunityPartition, WeightedEdge


def main() raises:
    var edges = [
        WeightedEdge(0, 1, 3),
        WeightedEdge(1, 2, 1),
        WeightedEdge(2, 3, 4),
    ]
    var labels = [1, 1, 3, 3]
    var groups = CommunityPartition(CommunityGraph(4, edges), labels)
    var coarse = groups.contract()
    print(coarse.graph.vertex_count(), coarse.graph.total_weight())
    var merged = [0, 0]
    print(coarse.expand(merged))
