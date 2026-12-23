"""Plan shipments with contracts and mandatory net deliveries."""
from datastructures import BoundedEdge, feasible_circulation


def main() raises:
    comptime E = BoundedEdge
    var e: List[E] = [
        E(0, 1, 2, 6),
        E(1, 2, 0, 3),
        E(0, 2, 0, 1),
        E(2, 0, 0, 1),
    ]
    var plan = feasible_circulation(3, e, [-4, 0, 4])
    print(plan.feasible, plan.edge_flows)
    var rejected = feasible_circulation(3, e, [-5, 0, 5])
    print(rejected.feasible, rejected.violating_set)
