"""Compare leaving an expensive pair exposed with requiring full coverage."""
from datastructures import WeightedEdge, weighted_matching


def main() raises:
    comptime E = WeightedEdge
    var edges: List[E] = [E(0, 1, 8), E(1, 2, 9), E(2, 3, -3)]
    for perfect in [False, True]:
        var m = weighted_matching(4, edges, require_perfect=perfect)
        if m.feasible:
            print(m.total_weight, m.mate, m.edge_ids)
