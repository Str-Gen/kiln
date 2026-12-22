"""Plan a trip subject to a toll budget."""
from datastructures import WeightedEdge, budgeted_shortest_path


def main() raises:
    comptime E = WeightedEdge
    var times: List[E] = [E(0, 1, 1), E(0, 1, 4), E(1, 2, 2), E(0, 2, 12)]
    var tolls: List[Int] = [6, 1, 2, 0]
    for budget in [0, 3, 8]:
        var trip = budgeted_shortest_path(3, times, tolls, 0, 2, budget)
        print(budget, trip.cost, trip.used, trip.edge_indices)
