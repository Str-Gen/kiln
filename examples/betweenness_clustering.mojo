"""Separate two triangles by cutting their bridge."""

from datastructures import (
    UndirectedEdge,
    BetweennessCut,
    betweenness_clustering,
)

comptime E = UndirectedEdge


def main() raises:
    var edges: List[E] = [
        E(0, 1),
        E(1, 2),
        E(2, 0),
        E(2, 3),
        E(3, 4),
        E(4, 5),
        E(5, 3),
    ]
    var clusters = betweenness_clustering(6, edges, threshold=5)
    print(clusters.labels)
    for cut in clusters.cuts:
        print(cut.edge_id, cut.score)

    var decisions = 0

    def stop_after_one(
        candidate: BetweennessCut, active: List[Int]
    ) raises {mut decisions} -> Bool:
        decisions += 1
        print(len(active), candidate.score)
        return decisions > 1

    var one = betweenness_clustering(6, edges, stop_when=stop_after_one)
    print(one.remaining)
