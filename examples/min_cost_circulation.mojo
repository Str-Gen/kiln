"""Choose inexpensive routes and include profitable cycles."""
from datastructures import BoundedEdge, min_cost_circulation


def main() raises:
    comptime E = BoundedEdge
    var e: List[E] = [
        E(0, 1, 1, 4),
        E(0, 1, 0, 5),
        E(1, 2, 0, 7),
        E(2, 1, 0, 2),
    ]
    var costs: List[Int64] = [6, 2, 1, -3]
    var answer = min_cost_circulation(3, e, costs, [-5, 0, 5])
    if answer.feasible:
        print("minimum cost", answer.total_cost)
        print("shipments", answer.edge_flows)
    else:
        print("violated demand cut", answer.violating_set)
