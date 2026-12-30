from datastructures import WeightedTailStats


def main() raises:
    var latency = WeightedTailStats[2](2, upper=True)
    latency.update(200, 1, variates=[80, 120])
    latency.update(10, 4, variates=[2, 8])
    latency.update(80, 3, variates=[60, 20])
    var summary = latency.snapshot(index_means=True)
    # A two-unit budget takes all of the first row and one third of the next.
    print(summary.whole_mean(0.75), summary.coherent_mean(0.75))
    print(summary.coherent_variate_means(0.75))
    print(summary.coherent_variate_means(0.75, relative=True))
