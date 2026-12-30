from datastructures import WeightedTailStats


def main() raises:
    # Each latency is accompanied by CPU and network time.
    var latency = WeightedTailStats[2](2, upper=True)
    latency.update(200, 1, variates=[80, 120])
    latency.update(10, 4, variates=[2, 8])
    latency.update(80, 3, variates=[60, 20])
    var summary = latency.snapshot()
    print(summary.whole_mean(0.75))
    print(summary.variate_means(0.75))
    print(summary.variate_means(0.75, relative=True))
