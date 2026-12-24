"""Summarize repeated values without expanding frequencies."""

from datastructures import WeightedStats


def main() raises:
    var values: List[Float64] = [3, 5, 6, 9]
    var weights: List[Float64] = [2, 0, 3, 1]
    var stats = WeightedStats()
    stats.update_all[4](values, weights)
    print(stats.count(), stats.total_weight())
    print(stats.mean(), stats.population_variance())
