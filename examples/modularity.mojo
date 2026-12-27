from datastructures import CommunityGraph, WeightedEdge


def main() raises:
    var edges = [WeightedEdge(0, 1, 3), WeightedEdge(2, 3, 3)]
    var graph = CommunityGraph(4, edges)
    var groups = [0, 0, 1, 1]
    print(graph.modularity(groups))  # 0.5
