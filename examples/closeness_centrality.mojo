"""Compare strict and reachability-adjusted closeness."""
from datastructures import UndirectedEdge, closeness_centrality


def main() raises:
    comptime E = UndirectedEdge
    var scores = closeness_centrality(4, [E(0, 1), E(0, 2)])
    for i in range(len(scores)):
        ref r = scores[i]
        print(i, r.reachable, r.distance_sum, r.normalized, r.adjusted)
