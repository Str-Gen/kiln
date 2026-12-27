"""Identify the repeating routes with least and greatest cost per leg."""
from datastructures import WeightedEdge, minimum_mean_cycle, maximum_mean_cycle


def main() raises:
    comptime E = WeightedEdge
    var routes: List[WeightedEdge] = [
        E(0, 1, 7),
        E(1, 2, -2),
        E(2, 0, -1),
        E(2, 1, -3),
        E(0, 1, 4),
    ]
    for route in [minimum_mean_cycle(3, routes), maximum_mean_cycle(3, routes)]:
        if route:
            print(route.value().edge_indices, route.value().mean())
