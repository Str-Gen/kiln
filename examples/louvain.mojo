from datastructures import CommunityGraph, WeightedEdge, louvain_clustering


def main() raises:
    var edges = [
        WeightedEdge(0, 1, 9),
        WeightedEdge(1, 2, 1),
        WeightedEdge(2, 3, 9),
    ]
    var result = louvain_clustering(CommunityGraph(4, edges))
    print(result.labels)  # [0, 0, 1, 1]
    print(result.quality, result.status)
