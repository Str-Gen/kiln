"""Merge two batches of paired readings without retaining their history."""

from datastructures import PairedStats


def main() raises:
    var load: List[Float64] = [1, 2, 4, 5]
    var latency: List[Float64] = [3, 5, 9, 11]
    var stats = PairedStats()
    stats.update_all[4](load, latency)
    var next = PairedStats()
    next.update(3, 7)
    stats.merge(next)
    print(stats.count(), stats.x_stats().mean(), stats.y_stats().mean())
    print(stats.population_covariance(), stats.correlation())
