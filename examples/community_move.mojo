from datastructures import CommunityGraph, CommunityPartition, WeightedEdge


def main() raises:
    var edges = [WeightedEdge(0, 1, 3), WeightedEdge(1, 2, 1)]
    var labels = [0, 1, 2]
    var groups = CommunityPartition(CommunityGraph(3, edges), labels)
    if groups.move_gain(1, 0) > 0:
        _ = groups.move(1, 0)
    print(groups.quality())
